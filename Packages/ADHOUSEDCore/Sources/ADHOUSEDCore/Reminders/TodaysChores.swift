import Foundation

/// What one person still has to do today. Reminders, the badge and the Live Activity all start from this list.
struct TodaysChores {
    /// Due, theirs to do and within what they said they can manage. Most pressing first.
    let left: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)]
    /// Due as well, but more than today's check-in left room for.
    let setAside: Set<UUID>

    init(
        _ chores: [ChoreTask],
        memberID: UUID?,
        capacity: DailyCapacity?,
        now: Date,
        calendar: Calendar
    ) {
        let due = FreshnessCalculator
            .sortedByUrgency(tasks: chores, forMemberID: memberID, now: now, calendar: calendar)
            .filter { pair in
                pair.snapshot.isActionableToday
                    && pair.task.isActionable(forMemberID: memberID, at: now)
                    && !pair.task.hasActiveUndoGraceWindow(at: now)
            }
        let setAside = capacity.map { capacity in
            DayPlanner.buildTodayPlan(from: due, capacity: capacity, memberID: memberID, now: now).quietDeferredIDSet
        } ?? []

        self.setAside = setAside
        left = due.filter { !setAside.contains($0.task.id) }
    }

    var ids: Set<UUID> { Set(left.map(\.task.id)) }
}
