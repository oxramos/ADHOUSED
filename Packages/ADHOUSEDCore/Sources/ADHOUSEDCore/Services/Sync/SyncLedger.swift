import Foundation

/// What this iPhone knows about the home in iCloud, kept in a file between syncs.
///
/// `records` holds what iCloud had when this iPhone last took it in. Comparing the chores here with it shows what
/// was changed on this iPhone since, and comparing iCloud with it shows what the others changed.
struct SyncLedger: Codable, Equatable {
    struct Entry: Codable, Equatable {
        var record: SyncRecord
        var stamp: CloudStamp
    }

    /// The home in iCloud this belongs to.
    let zoneID: String
    /// The home on this iPhone, or `nil` before the first sync. After starting over there is a new one, which has
    /// nothing to do with the old records.
    var homeID: UUID?
    /// Up to where changes were read. `nil` reads everything again.
    var token: Data?
    var records: [String: Entry] = [:]
    /// Changes on their way to iCloud. One is still here at the next sync when the answer got lost, so it may have
    /// arrived or not.
    var unconfirmed: [String: SyncRecord] = [:]
    /// Completions iCloud has, with their dates.
    var completions: [UUID: Date] = [:]
    /// Deletions iCloud has, by record name.
    var removals: [String: RemovalLog.Entry] = [:]
    /// Set until the first sync after joining someone else's home, when their name and hours replace the ones here.
    var isJoining = false
    /// Set when iCloud refused shared history, for example because its database isn't set up for it yet.
    var historyPausedUntil: Date?

    init(zoneID: String, isJoining: Bool = false) {
        self.zoneID = zoneID
        self.isJoining = isJoining
    }

    /// Remembers a completion or deletion that iCloud has. Other kinds of records are compared value by value instead.
    mutating func noteHistory(name: String, kind: String, values: [String: SyncValue]) {
        switch CloudKind(rawValue: kind) {
        case .completion:
            if let id = CloudKind.completion.id(in: name), let date = values["completedAt"]?.date {
                completions[id] = date
            }
        case .removal:
            removals[name] = RemovalLog.Entry(cloudValues: values)
        case .home, .person, .chore, nil:
            break
        }
    }

    mutating func forgetHistory(name: String) {
        removals[name] = nil
        if let id = CloudKind.completion.id(in: name) { completions[id] = nil }
    }

    /// Whether iCloud ever had the thing that was deleted. If not, nobody else needs to hear about it.
    func knows(_ removal: RemovalLog.Entry) -> Bool {
        switch removal.subject {
        case .chore: records[CloudKind.chore.name(for: removal.id)] != nil
        case .person: records[CloudKind.person.name(for: removal.id)] != nil
        case .completion: completions[removal.id] != nil
        }
    }
}
