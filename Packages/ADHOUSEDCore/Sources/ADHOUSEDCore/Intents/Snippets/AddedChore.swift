import Foundation

/// A chore that Siri just added, with everything it understood. Plain values, so nothing from the database ends up in a
/// snippet.
struct AddedChore: Sendable {
    let chore: WidgetChore
    /// "Due tomorrow · Every week", "15 min · Kitchen · Sam" and "Alarm at 8:00 PM".
    let details: [String]
}

extension AddedChore {
    /// `nil` when the chore isn't in the home anymore, because adding it was undone.
    @MainActor
    init?(id: String, now: Date = .now) throws {
        let home = try HomeRecords(in: IntentHome.open())
        guard let task = home.chores.first(where: { $0.id.uuidString == id }) else { return nil }
        let snapshot = FreshnessCalculator.snapshot(for: task, now: now)
        chore = WidgetChore(task, snapshot: snapshot, in: home, now: now)

        // "Every week, when you can" already says that there's no day it has to be done.
        let due = snapshot.isOpenFlexiblePickup ? nil : chore.due
        details = [
            [due, chore.schedule],
            [chore.duration, chore.room.title, Self.owner(of: task, in: home, now: now)],
            [Self.reminders(of: task, now: now)]
        ]
        .map { $0.compactMap { $0 }.joined(separator: " · ") }
        .filter { !$0.isEmpty }
    }

    @MainActor
    private static func owner(of chore: ChoreTask, in home: HomeRecords, now: Date) -> String? {
        guard home.members.count > 1, let id = chore.responsibleMemberID(at: now) else { return nil }
        return id == home.activeMember?.id ? "Yours" : home.members.first { $0.id == id }?.displayName
    }

    /// Only what's out of the ordinary. Chores without a due date have no reminders of their own.
    @MainActor
    private static func reminders(of chore: ChoreTask, now: Date) -> String? {
        guard !chore.isFlexibleWhenAble else { return nil }
        guard chore.remindersEnabled else { return "No reminders" }
        switch chore.intensityTier {
        case .gentlePings: return nil
        case .stickyLiveActivity: return "Stays on the Lock Screen"
        case .cutoffSystemAlarm:
            let alarm = Calendar.current.time(atMinute: chore.alarmCutoffMinutes, after: now)
            return "Alarm at \(alarm.formatted(date: .omitted, time: .shortened))"
        }
    }
}
