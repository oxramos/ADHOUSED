import Foundation

/// Notes what was deleted on purpose, and when.
///
/// A chore that exists on only one of two iPhones is either new there or was deleted on the other one. Only a note
/// made at the moment of deleting tells the two apart, so sync never deletes anything without one.
struct RemovalLog: @unchecked Sendable {
    enum Subject: String, Codable, Sendable {
        case chore
        case person
        case completion
    }

    struct Entry: Codable, Hashable, Sendable {
        let id: UUID
        let subject: Subject
        let date: Date
    }

    /// The log of this iPhone. Tests that play two iPhones give each its own.
    @TaskLocal static var current = RemovalLog()

    private static let storageKey = "adhoused.removals"
    /// Safe to use from any thread, which the compiler doesn't know.
    private let defaults: UserDefaults

    init(defaults: UserDefaults = SharedAppGroup.sharedUserDefaults) {
        self.defaults = defaults
    }

    var entries: [Entry] {
        guard let data = defaults.data(forKey: Self.storageKey) else { return [] }
        return (try? JSONDecoder().decode([Entry].self, from: data)) ?? []
    }

    /// Adds entries, keeping the latest date for each thing, and drops the ones that don't matter anymore.
    func add(_ new: [Entry], now: Date = .now) {
        guard !new.isEmpty else { return }
        let cutoff = SharedHistory.cutoff(now: now)
        var latest: [UUID: Entry] = [:]
        for entry in entries + new {
            // There are few deleted chores and people, and each note keeps something from coming back. Completions are
            // only shared for a while, so their notes don't have to last longer.
            if entry.subject == .completion, entry.date < cutoff { continue }
            if let known = latest[entry.id], known.date >= entry.date { continue }
            latest[entry.id] = entry
        }
        save(latest.values.sorted { ($0.date, $0.id.uuidString) < ($1.date, $1.id.uuidString) })
    }

    /// Forgets that something was deleted, because it's back.
    func forget(_ ids: Set<UUID>) {
        let current = entries
        let kept = current.filter { !ids.contains($0.id) }
        if kept.count != current.count { save(kept) }
    }

    func clear() {
        defaults.removeObject(forKey: Self.storageKey)
    }

    private func save(_ entries: [Entry]) {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }
}

/// How far back completions are shared. Older ones stay on the iPhones that already have them.
enum SharedHistory {
    static let days = 120

    static func cutoff(now: Date, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: -days, to: now) ?? .distantPast
    }
}
