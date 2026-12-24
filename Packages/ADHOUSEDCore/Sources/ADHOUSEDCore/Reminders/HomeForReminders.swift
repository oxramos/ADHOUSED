import Foundation
import SwiftData

/// The stored home as it matters for reminders: what is due, whose turn it is, and what is resting. Read it in one go
/// and finish with it before waiting for anything, because its chores can be changed or deleted in the meantime.
@MainActor
struct HomeForReminders {
    let chores: [ChoreTask]
    let due: DueCalendar
    let today: TodaysChores
    /// Chores this person finished today.
    let doneToday: Set<UUID>
    private let capacity: DailyCapacity?
    private let onTimer: ChoreOnTimer?

    init(in context: ModelContext, now: Date, calendar: Calendar) throws {
        let preferences = ADHOUSEDPreferences.shared
        let people = try TaskActionService.people(in: context)
        let person = people.first { $0.id == preferences.activeMemberID } ?? people.first
        // In a home of one, every chore is that person's.
        let memberID = people.count > 1 ? person?.id : nil
        chores = try context.fetch(FetchDescriptor<ChoreTask>())
        due = DueCalendar(
            household: try TaskActionService.home(in: context),
            breaks: preferences.activeOrUpcomingVacationBreaks(at: now),
            memberID: memberID,
            now: now,
            calendar: calendar
        )
        onTimer = FocusTimerController.shared.session?.work(at: now)

        let startOfDay = calendar.startOfDay(for: now)
        let history = try context.fetch(
            FetchDescriptor<CompletionRecord>(predicate: #Predicate { $0.completedAt >= startOfDay })
        )
        doneToday = Set(
            history
                .filter { !$0.isPartial && (memberID == nil || $0.completedByMemberID == memberID) }
                .map(\.taskID)
        )
        capacity = preferences.activeDailyCapacity(at: now, calendar: calendar)?
            .counting(history, by: memberID, of: chores)
        today = TodaysChores(chores, memberID: memberID, capacity: capacity, now: now, calendar: calendar)
    }

    var isResting: Bool { due.pauseEnd(at: due.now) != nil }

    /// How many chores the badge on the app's icon counts.
    var badgeCount: Int { isResting ? 0 : today.left.count }

    /// Chores that are due and this person's to do, whether or not they fit into today.
    var dueChoreIDs: Set<UUID> {
        isResting ? [] : Set(chores.filter { due.isDue($0, at: due.now) }.map(\.id))
    }

    /// Chores whose reminders may stay on the Lock Screen. Everything else is done, put off, being worked on, or no
    /// longer this person's.
    var remindedChoreIDs: Set<UUID> {
        guard !isResting else { return [] }
        let open = chores.filter { due.isOpenWheneverYouCan($0, at: due.now) }
        return Set((today.left.map(\.task) + open).filter(\.remindersEnabled).map(\.id))
            .subtracting([onTimer?.choreID].compactMap { $0 })
    }

    /// A new day begins, a pause ends or a chore that was put off comes back, whichever is first.
    var nextChange: Date {
        let returns = chores.flatMap { [$0.pausedUntil, $0.deferredUntilDate] } + [due.pauseEnd(at: due.now)]
        return returns.compactMap { $0 }.filter { $0 > due.now }.reduce(due.day(1), min)
    }

    var alarms: [PlannedChoreAlarm] { ChoreAlarmPlanner.alarms(for: chores, due: due) }

    func reminders(alarmsCanRing: Bool, announcement: MorningAnnouncement? = nil) -> [PlannedNagSlot] {
        let preferences = ADHOUSEDPreferences.shared
        var options = ReminderOptions()
        options.weeklySummary = preferences.openChoresDigestConfig
        options.setAsideToday = today.setAside
        options.groupsNearby = preferences.groupsNearbyReminders
        options.alarms = alarms
        options.alarmsCanRing = alarmsCanRing
        options.announcement = announcement
        options.onTimer = onTimer
        options.morningOnlyDays = 5
        return ReminderPlanner(chores: chores, due: due, options: options).slots()
    }

    var todayActivity: TodayActivityPlanner {
        TodayActivityPlanner(
            chores: chores,
            doneToday: doneToday,
            due: due,
            capacity: capacity,
            mode: ADHOUSEDPreferences.shared.liveActivityMode,
            timedChoreID: FocusTimerController.shared.session.flatMap { $0.isForgotten(at: due.now) ? nil : $0.taskID },
            look: .current
        )
    }
}
