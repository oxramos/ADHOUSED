import Foundation

/// The kinds of records a home has in iCloud. Version 1 knows the first three and ignores the others.
enum CloudKind: String {
    case home = "Household"
    case person = "HouseholdMember"
    case chore = "ChoreTask"
    /// Added in 2.0. Written once and never changed.
    case completion = "CompletionRecord"
    /// Added in 2.0. Says that a chore, a person or a completion was deleted on purpose.
    case removal = "Removal"

    /// The one record that everything else in the home belongs to.
    static let homeName = "Household-Primary"

    private var prefix: String {
        switch self {
        case .home: "Household-"
        case .person: "Member-"
        case .chore: "ChoreTask-"
        case .completion: "Completion-"
        case .removal: "Removal-"
        }
    }

    func name(for id: UUID) -> String {
        prefix + id.uuidString
    }

    func id(in name: String) -> UUID? {
        name.hasPrefix(prefix) ? UUID(uuidString: String(name.dropFirst(prefix.count))) : nil
    }
}

extension RemovalLog.Entry {
    /// Something can be deleted, brought back and deleted again, so the time is part of the name.
    var cloudName: String {
        "\(CloudKind.removal.name(for: id))-\(Int64((date.timeIntervalSince1970 * 1000).rounded()))"
    }

    var cloudValues: [String: SyncValue] {
        [
            "subjectUUID": .text(id.uuidString),
            "subjectKind": .text(subject.rawValue),
            "removedAt": SyncValue(date)
        ]
    }

    /// `nil` for kinds that a newer app version added.
    init?(cloudValues values: [String: SyncValue]) {
        guard let id = values["subjectUUID"]?.text.flatMap(UUID.init(uuidString:)),
              let subject = values["subjectKind"]?.text.flatMap(RemovalLog.Subject.init(rawValue:)),
              let date = values["removedAt"]?.date else { return nil }
        self.init(id: id, subject: subject, date: date)
    }
}
