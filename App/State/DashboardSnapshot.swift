import Foundation
import ADHOUSEDCore

public struct DashboardSnapshot {
    public let activeUnarchivedTasks: [ChoreTask]
    public let populatedRooms: [RoomCategory]
    public let roomHealthByRoom: [RoomCategory: (averageFill: Double, dueCount: Int, totalCount: Int)]

    public let prioritizedAllUnfiltered: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)]
    public let prioritizedFiltered: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)]

    public let activeCapacity: DailyCapacity?
    public let dueTodayAllForMe: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)]
    public let dueTodayPrimary: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)]
    public let alsoDueQuietlyToday: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)]
    public let dueForPartnerToday: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)]
    public let openWhenAbleItems: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)]
    public let notDueYetItems: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)]

    public let overdueCount: Int
    public let nextFocusCandidate: ChoreTask?

    public let learnedDurationsByTaskID: [UUID: LearnedDurationInsight]
    public let cadenceSuggestionsByTaskID: [UUID: AdaptiveCadenceSuggestion]
    public let weeklyWins: WeeklyWinsRecap

    public var actionableDueTodayCount: Int {
        dueTodayPrimary.filter { !$0.task.hasActiveUndoGraceWindow() }.count
    }

    public var actionableDueTodayMinutes: Int {
        dueTodayPrimary
            .filter { !$0.task.hasActiveUndoGraceWindow() }
            .reduce(0) { $0 + max(1, $1.task.estimatedMinutes) }
    }

    public static func build(
        tasks: [ChoreTask],
        members: [HouseholdMember],
        activeMember: HouseholdMember?,
        completions: [CompletionRecord] = [],
        deferrals: [DeferralEvent] = [],
        selectedRoom: RoomCategory?,
        lowSpoonsOnly: Bool,
        showEveryoneChores: Bool,
        prefs: ADHOUSEDPreferences,
        now: Date = .now
    ) -> DashboardSnapshot {
        let activeTasks = tasks.filter { !$0.isArchived }
        let memberID = activeMember?.id
        let activeCapacity = prefs.activeDailyCapacity(at: now)

        // Single urgency pass over all unarchived tasks
        let prioritizedAll = FreshnessCalculator.sortedByUrgency(
            tasks: activeTasks,
            forMemberID: memberID,
            now: now
        )

        // Precompute room health & populated rooms from the single prioritized snapshot array
        var roomStats: [RoomCategory: (fillSum: Double, due: Int, total: Int)] = [:]
        for pair in prioritizedAll {
            let room = pair.task.room
            var current = roomStats[room] ?? (0, 0, 0)
            current.fillSum += pair.snapshot.batteryFill
            if pair.snapshot.isActionableToday {
                current.due += 1
            }
            current.total += 1
            roomStats[room] = current
        }

        var healthByRoom: [RoomCategory: (averageFill: Double, dueCount: Int, totalCount: Int)] = [:]
        var populated: [RoomCategory] = []
        for room in RoomCategory.allCases {
            if let stat = roomStats[room], stat.total > 0 {
                populated.append(room)
                healthByRoom[room] = (stat.fillSum / Double(stat.total), stat.due, stat.total)
            } else {
                healthByRoom[room] = (1.0, 0, 0)
            }
        }

        // Apply active room & quick-energy filters without re-computing snapshots
        let filtered = prioritizedAll.filter { pair in
            if let selectedRoom, pair.task.room != selectedRoom {
                return false
            }
            if lowSpoonsOnly && !pair.task.isQuickLowSpoonWin {
                return false
            }
            return true
        }

        // Partition due today for me vs partner
        let dueForMeUnplanned = filtered.filter { pair in
            if pair.task.hasActiveUndoGraceWindow(at: now) {
                return true
            }
            guard pair.snapshot.isActionableToday else { return false }
            if showEveryoneChores || members.count <= 1 {
                return true
            }
            return pair.task.isActionable(forMemberID: memberID, at: now)
        }

        let dueTodayPrimary: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)]
        let alsoDueQuietlyToday: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)]

        if let capacity = activeCapacity {
            let plan = DayPlanner.buildTodayPlan(
                from: dueForMeUnplanned,
                capacity: capacity,
                memberID: memberID,
                now: now
            )
            let planSet = plan.planIDSet
            dueTodayPrimary = dueForMeUnplanned.filter {
                $0.task.hasActiveUndoGraceWindow(at: now) || planSet.contains($0.task.id)
            }
            alsoDueQuietlyToday = dueForMeUnplanned.filter {
                !$0.task.hasActiveUndoGraceWindow(at: now) && !planSet.contains($0.task.id)
            }
        } else {
            dueTodayPrimary = dueForMeUnplanned
            alsoDueQuietlyToday = []
        }

        let dueForPartner: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)] = (members.count > 1 && !showEveryoneChores)
            ? filtered.filter {
                $0.snapshot.isActionableToday &&
                !$0.task.isActionable(forMemberID: memberID, at: now) &&
                !$0.task.hasActiveUndoGraceWindow(at: now)
            }
            : []

        let openWhenAble = filtered
            .filter { $0.snapshot.isOpenFlexiblePickup && !$0.task.hasActiveUndoGraceWindow(at: now) }
            .sorted { lhs, rhs in
                let lhsMine = lhs.task.isClaimed(by: memberID, at: now)
                let rhsMine = rhs.task.isClaimed(by: memberID, at: now)
                if lhsMine != rhsMine { return lhsMine }
                let lhsUnclaimed = lhs.task.activeClaimedByMemberID(at: now) == nil
                let rhsUnclaimed = rhs.task.activeClaimedByMemberID(at: now) == nil
                if lhsUnclaimed != rhsUnclaimed { return lhsUnclaimed }
                return lhs.task.estimatedMinutes < rhs.task.estimatedMinutes
            }

        let notDueYet = filtered.filter {
            !$0.snapshot.isActionableToday &&
            !$0.snapshot.isOpenFlexiblePickup &&
            !$0.task.hasActiveUndoGraceWindow(at: now)
        }

        let overdueTotal = prioritizedAll.filter { pair in
            pair.snapshot.stage == .needsAttentionNow &&
            (members.count <= 1 || pair.task.isActionable(forMemberID: memberID, at: now))
        }.count

        let nextCandidate = DayPlanner.pickOne(
            from: filtered,
            excluding: [],
            capacity: activeCapacity,
            memberID: memberID,
            now: now
        ) ?? DayPlanner.pickOne(
            from: prioritizedAll,
            excluding: [],
            capacity: activeCapacity,
            memberID: memberID,
            now: now
        )

        var learnedMap: [UUID: LearnedDurationInsight] = [:]
        var cadenceMap: [UUID: AdaptiveCadenceSuggestion] = [:]
        for task in activeTasks {
            if let learned = InsightsEngine.learnedDuration(for: task, completions: completions) {
                learnedMap[task.id] = learned
            }
            if let cadence = InsightsEngine.adaptiveCadence(for: task, completions: completions, deferrals: deferrals, now: now) {
                cadenceMap[task.id] = cadence
            }
        }
        let weeklyWins = InsightsEngine.weeklyWins(tasks: tasks, completions: completions, now: now)

        return DashboardSnapshot(
            activeUnarchivedTasks: activeTasks,
            populatedRooms: populated,
            roomHealthByRoom: healthByRoom,
            prioritizedAllUnfiltered: prioritizedAll,
            prioritizedFiltered: filtered,
            activeCapacity: activeCapacity,
            dueTodayAllForMe: dueForMeUnplanned,
            dueTodayPrimary: dueTodayPrimary,
            alsoDueQuietlyToday: alsoDueQuietlyToday,
            dueForPartnerToday: dueForPartner,
            openWhenAbleItems: openWhenAble,
            notDueYetItems: notDueYet,
            overdueCount: overdueTotal,
            nextFocusCandidate: nextCandidate,
            learnedDurationsByTaskID: learnedMap,
            cadenceSuggestionsByTaskID: cadenceMap,
            weeklyWins: weeklyWins
        )
    }
}
