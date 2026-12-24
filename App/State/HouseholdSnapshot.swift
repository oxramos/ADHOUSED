import ADHOUSEDCore
import Foundation

/// A chore together with how fresh it is right now.
struct ChoreItem: Identifiable {
    let chore: ChoreTask
    let freshness: TaskFreshnessSnapshot
    /// Just finished: the row shows its check mark in place for a moment before it moves to "Done today".
    var isSettling = false

    var id: UUID { chore.id }
}

struct DoneItem: Identifiable {
    let record: CompletionRecord
    let chore: ChoreTask?
    let member: HouseholdMember?

    var id: UUID { record.id }
}

struct RoomSummary: Identifiable {
    let room: RoomCategory
    let chores: [ChoreItem]
    /// Average freshness of the room's chores, 0...1.
    let freshness: Double
    let dueCount: Int

    var id: RoomCategory { room }

    var stage: FreshnessStage { FreshnessStage(roomFreshness: freshness, dueCount: dueCount) }
}

extension FreshnessStage {
    init(roomFreshness: Double, dueCount: Int) {
        switch roomFreshness {
        case 0.66...: self = .fresh
        case 0.33..<0.66: self = .warming
        default: self = dueCount > 0 ? .needsAttentionNow : .dueToday
        }
    }
}

/// What the Today list leaves out, if anything.
struct ChoreFilter: Equatable {
    var room: RoomCategory?
    var quickOnly = false
    var includesEveryone = false

    var isActive: Bool { room != nil || quickOnly || includesEveryone }
}

/// Everything the screens show, worked out once per change instead of in each view.
struct HouseholdSnapshot {
    let now: Date
    let household: Household?
    let members: [HouseholdMember]
    let activeMember: HouseholdMember?
    let capacity: DailyCapacity?

    /// All active chores, most pressing first. Not affected by the Today filter.
    let chores: [ChoreItem]
    let archivedChores: [ChoreTask]
    let rooms: [RoomSummary]
    /// Average freshness of the whole home, 0...1.
    let homeFreshness: Double

    /// Due today for the active member and within today's energy.
    let dueToday: [ChoreItem]
    /// Due today, but more than today's check-in said there is room for.
    let savedForLater: [ChoreItem]
    /// Due today and someone else's turn.
    let dueForOthers: [ChoreItem]
    /// Flexible chores that are open whenever there's time.
    let whenAble: [ChoreItem]
    let notDueYet: [ChoreItem]
    let doneToday: [DoneItem]
    let upNext: ChoreItem?
    /// Chores well past their usual rhythm that are the active member's to do.
    let overdueCount: Int

    let completions: [CompletionRecord]
    let learnedDurations: [UUID: LearnedDurationInsight]
    let cadenceSuggestions: [UUID: AdaptiveCadenceSuggestion]

    var householdID: UUID? { household?.id }
    var isShared: Bool { members.count > 1 }

    /// Due today and not finished yet.
    var remaining: [ChoreItem] { dueToday.filter { !$0.isSettling } }
    var remainingMinutes: Int { remaining.reduce(0) { $0 + max(1, $1.chore.estimatedMinutes) } }

    /// Share of today's chores already done, 0...1. A day with nothing due counts as done.
    var dayProgress: Double {
        let total = doneToday.count + remaining.count
        return total == 0 ? 1 : Double(doneToday.count) / Double(total)
    }

    func item(for choreID: UUID) -> ChoreItem? {
        chores.first { $0.id == choreID }
    }

    func member(_ id: UUID?) -> HouseholdMember? {
        id.flatMap { id in members.first { $0.id == id } }
    }

    func room(_ room: RoomCategory) -> RoomSummary? {
        rooms.first { $0.room == room }
    }

    struct Source {
        var households: [Household]
        var members: [HouseholdMember]
        var tasks: [ChoreTask]
        var completions: [CompletionRecord]
        var deferrals: [DeferralEvent]
    }

    static func build(
        from source: Source,
        preferences: ADHOUSEDPreferences,
        filter: ChoreFilter = ChoreFilter(),
        settling: [UUID: TaskFreshnessSnapshot] = [:],
        passedOver: Set<UUID> = [],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> HouseholdSnapshot {
        let activeMember = source.members.first { $0.id == preferences.activeMemberID } ?? source.members.first
        let memberID = activeMember?.id
        let isShared = source.members.count > 1
        let capacity = preferences.activeDailyCapacity(at: now, calendar: calendar)?
            .counting(source.completions, by: isShared ? memberID : nil, of: source.tasks)
        let activeTasks = source.tasks.filter { !$0.isArchived }

        let pairs = activeTasks.map { task in
            (task: task, snapshot: settling[task.id] ?? FreshnessCalculator.snapshot(for: task, now: now, calendar: calendar))
        }
        let chores = FreshnessCalculator.sortedByUrgency(pairs, forMemberID: memberID, now: now).map {
            ChoreItem(chore: $0.task, freshness: $0.snapshot, isSettling: settling[$0.task.id] != nil)
        }

        let rooms = RoomCategory.allCases.compactMap { room -> RoomSummary? in
            let inRoom = chores.filter { $0.chore.room == room }
            guard !inRoom.isEmpty else { return nil }
            return RoomSummary(
                room: room,
                chores: inRoom,
                freshness: averageFill(inRoom),
                dueCount: inRoom.count { $0.freshness.isActionableToday && !$0.isSettling }
            )
        }

        let visible = chores.filter { item in
            (filter.room == nil || item.chore.room == filter.room) &&
                (!filter.quickOnly || item.chore.isQuickLowSpoonWin)
        }
        func isMine(_ item: ChoreItem) -> Bool {
            item.isSettling || !isShared || item.chore.isActionable(forMemberID: memberID, at: now)
        }
        let due = visible.filter { $0.freshness.isActionableToday || $0.isSettling }
        let mineDue = due.filter { filter.includesEveryone || isMine($0) }
        let othersDue = filter.includesEveryone ? [] : due.filter { !isMine($0) }

        var dueToday = mineDue
        var savedForLater: [ChoreItem] = []
        if let capacity {
            // What was just finished counts as done, so it doesn't take up room anymore.
            let plan = DayPlanner.buildTodayPlan(
                from: mineDue.filter { !$0.isSettling }.map { (task: $0.chore, snapshot: $0.freshness) },
                capacity: capacity,
                memberID: memberID,
                now: now
            )
            let planned = plan.planIDSet
            dueToday = mineDue.filter { $0.isSettling || planned.contains($0.id) }
            savedForLater = mineDue.filter { !$0.isSettling && !planned.contains($0.id) }
        }

        let whenAble = visible
            .filter { $0.freshness.isOpenFlexiblePickup && !$0.isSettling }
            .sorted { pickupRank($0, memberID: memberID, now: now) < pickupRank($1, memberID: memberID, now: now) }

        let tasksByID = Dictionary(source.tasks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let membersByID = Dictionary(source.members.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let startOfToday = calendar.startOfDay(for: now)
        let doneToday = source.completions
            .filter { $0.completedAt >= startOfToday && settling[$0.taskID] == nil }
            .map { record in
                DoneItem(
                    record: record,
                    chore: tasksByID[record.taskID],
                    member: record.completedByMemberID.flatMap { membersByID[$0] }
                )
            }

        let insights = InsightsEngine.insights(
            for: activeTasks,
            completions: source.completions,
            deferrals: source.deferrals,
            now: now
        )

        return HouseholdSnapshot(
            now: now,
            household: source.households.first,
            members: source.members,
            activeMember: activeMember,
            capacity: capacity,
            chores: chores,
            archivedChores: source.tasks.filter(\.isArchived),
            rooms: rooms,
            homeFreshness: averageFill(chores),
            dueToday: dueToday,
            savedForLater: savedForLater,
            dueForOthers: othersDue,
            whenAble: whenAble,
            notDueYet: visible.filter {
                !$0.freshness.isActionableToday && !$0.freshness.isOpenFlexiblePickup && !$0.isSettling
            },
            doneToday: doneToday,
            upNext: pickUpNext(from: dueToday, passedOver: passedOver, capacity: capacity, memberID: memberID, now: now),
            overdueCount: chores.count {
                $0.freshness.stage == .needsAttentionNow && !$0.isSettling &&
                    (!isShared || $0.chore.isActionable(forMemberID: memberID, at: now))
            },
            completions: source.completions,
            learnedDurations: insights.learnedDurations,
            cadenceSuggestions: insights.cadenceSuggestions
        )
    }

    /// The suggestion skips chores the person asked to pass over, and starts again once every chore has had a turn.
    private static func pickUpNext(
        from due: [ChoreItem],
        passedOver: Set<UUID>,
        capacity: DailyCapacity?,
        memberID: UUID?,
        now: Date
    ) -> ChoreItem? {
        // A chore that is showing its check mark keeps its place until it moves on.
        if let settling = due.first(where: \.isSettling) { return settling }
        let candidates = due.map { (task: $0.chore, snapshot: $0.freshness) }
        let pick = DayPlanner.pickOne(
            from: candidates,
            excluding: passedOver,
            capacity: capacity,
            memberID: memberID,
            now: now
        )
        return pick.flatMap { chosen in due.first { $0.id == chosen.id } } ?? due.first
    }

    private static func averageFill(_ items: [ChoreItem]) -> Double {
        guard !items.isEmpty else { return 1 }
        return items.reduce(0) { $0 + ($1.isSettling ? 1 : $1.freshness.batteryFill) } / Double(items.count)
    }

    /// Mine first, then unclaimed, then shortest.
    private static func pickupRank(_ item: ChoreItem, memberID: UUID?, now: Date) -> Int {
        let owner = item.chore.activeClaimedByMemberID(at: now)
        let group = owner == nil ? 1 : (owner == memberID ? 0 : 2)
        return group * 10_000 + item.chore.estimatedMinutes
    }
}
