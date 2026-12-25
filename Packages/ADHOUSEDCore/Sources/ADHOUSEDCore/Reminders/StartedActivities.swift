import Foundation

/// Remembers which Live Activities the app started for a day. One that is gone although the app didn't end it was
/// swiped away, and shouldn't come back uninvited the same day.
public enum StartedActivities {
    private struct Entry: Codable {
        let id: String
        let start: Date
        let mode: LiveActivityMode
        let build: String
    }

    private static let key = "adhoused.startedActivities"

    static func add(id: String, start: Date, mode: LiveActivityMode) {
        entries.append(Entry(id: id, start: start, mode: mode, build: build))
        // Yesterday's don't matter anymore. A few days are plenty for any time zone.
        entries.removeAll { $0.start < start.addingTimeInterval(-3 * 86_400) }
    }

    /// Call before ending an activity, so it doesn't look like the person did.
    static func remove(id: String) {
        guard entries.contains(where: { $0.id == id }) else { return }
        entries.removeAll { $0.id == id }
    }

    /// The next activity may start again, whatever happened to the ones before it.
    public static func forgetAll() {
        if !entries.isEmpty { entries = [] }
    }

    static func contains(startedOn day: Date, calendar: Calendar) -> Bool {
        !started(on: day, calendar: calendar).isEmpty
    }

    /// Choosing other chores for the Lock Screen counts as an invitation. So does an update of the app, which can take
    /// its activities with it.
    static func wereRemoved(on day: Date, mode: LiveActivityMode, existing: [String], calendar: Calendar) -> Bool {
        started(on: day, calendar: calendar).contains {
            $0.mode == mode && $0.build == build && !existing.contains($0.id)
        }
    }

    private static func started(on day: Date, calendar: Calendar) -> [Entry] {
        entries.filter { $0.start <= day && calendar.isDate($0.start, inSameDayAs: day) }
    }

    private static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
    }

    private static var entries: [Entry] {
        get {
            SharedAppGroup.sharedUserDefaults.data(forKey: key)
                .flatMap { try? JSONDecoder().decode([Entry].self, from: $0) } ?? []
        }
        set {
            SharedAppGroup.sharedUserDefaults.set(try? JSONEncoder().encode(newValue), forKey: key)
        }
    }
}
