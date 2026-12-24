import Foundation

/// The chores that matter right now, picked and ordered the way the Today screen does it, so Siri and the widgets never
/// suggest something other than the app.
@MainActor
struct ChoresForToday {
    typealias Item = (task: ChoreTask, snapshot: TaskFreshnessSnapshot)

    /// Due today and within today's energy. What's up next comes first.
    let due: [Item]
    /// Open whenever there's time: the person's own first, then the shortest.
    let whenAble: [Item]
    /// Not due yet, soonest first.
    let comingUp: [Item]

    /// What to do next: a chore that's due, or else one that's open whenever there's time.
    var upNext: ChoreTask? { (due.first ?? whenAble.first)?.task }

    init(
        in home: HomeRecords,
        onlyMine: Bool = true,
        now: Date = .now,
        including isIncluded: (ChoreTask) -> Bool = { _ in true }
    ) {
        let memberID = home.activeMember?.id
        let items = FreshnessCalculator.sortedByUrgency(
            tasks: home.chores.filter { isIncluded($0) && (!onlyMine || home.isMine($0, at: now)) },
            forMemberID: memberID,
            now: now
        )

        due = Self.plan(
            items.filter(\.snapshot.isActionableToday),
            for: home.capacity(at: now),
            memberID: memberID,
            now: now
        )
        func rank(_ item: Item) -> Int { Self.pickupRank(item, memberID: memberID, now: now) }
        whenAble = items.filter(\.snapshot.isOpenFlexiblePickup).sorted { rank($0) < rank($1) }
        comingUp = items
            .filter { !$0.snapshot.isActionableToday && !$0.snapshot.isOpenFlexiblePickup }
            .sorted { $0.snapshot.dueDate < $1.snapshot.dueDate }
    }

    /// Leaves out what today's check-in has no room for, and puts the best chore to do next at the top.
    private static func plan(_ due: [Item], for capacity: DailyCapacity?, memberID: UUID?, now: Date) -> [Item] {
        var planned = due
        if let capacity {
            let plan = DayPlanner.buildTodayPlan(from: due, capacity: capacity, memberID: memberID, now: now).planIDSet
            planned = due.filter { plan.contains($0.task.id) }
        }
        guard let upNext = DayPlanner.pickOne(from: planned, capacity: capacity, memberID: memberID, now: now),
              let position = planned.firstIndex(where: { $0.task.id == upNext.id }) else {
            return planned
        }
        planned.insert(planned.remove(at: position), at: 0)
        return planned
    }

    /// Mine first, then unclaimed, then taken by someone else. The shortest first within each group.
    private static func pickupRank(_ item: Item, memberID: UUID?, now: Date) -> Int {
        let owner = item.task.activeClaimedByMemberID(at: now)
        let group = owner == nil ? 1 : (owner == memberID ? 0 : 2)
        return group * 10_000 + item.task.estimatedMinutes
    }
}
