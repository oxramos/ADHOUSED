import ADHOUSEDCore
import Foundation

extension HouseholdSnapshot {
    /// Chores the active person could do right now. The filter on Today doesn't apply here.
    var dueForMe: [ChoreItem] {
        chores.filter { $0.freshness.isActionableToday && !$0.isSettling && isMine($0) }
    }

    /// Chores without a due day that the active person could pick up.
    var openForMe: [ChoreItem] {
        chores.filter { $0.freshness.isOpenFlexiblePickup && !$0.isSettling && isMine($0) }
    }

    func isMine(_ item: ChoreItem) -> Bool {
        !isShared || item.chore.isActionable(forMemberID: activeMember?.id, at: now)
    }

    /// What fits a day with that much time and energy, best first, and what can wait.
    func plan(_ due: [ChoreItem], for capacity: DailyCapacity) -> (fits: [ChoreItem], canWait: [ChoreItem]) {
        let plan = DayPlanner.buildTodayPlan(
            from: due.map { (task: $0.chore, snapshot: $0.freshness) },
            capacity: capacity,
            memberID: activeMember?.id,
            now: now
        )
        return (plan.planTaskIDs.compactMap(item(for:)), plan.quietDeferredTaskIDs.compactMap(item(for:)))
    }

    /// The best one to do now out of a few.
    func bestChore(among items: [ChoreItem], for capacity: DailyCapacity?) -> ChoreItem? {
        let pick = DayPlanner.pickOne(
            from: items.map { (task: $0.chore, snapshot: $0.freshness) },
            capacity: capacity,
            memberID: activeMember?.id,
            now: now
        )
        return pick.flatMap { item(for: $0.id) }
    }
}

extension ChoreTask {
    /// A first stretch short enough to say yes to. The rest usually follows by itself.
    var easyStartMinutes: Int { min(5, max(2, estimatedMinutes)) }
}
