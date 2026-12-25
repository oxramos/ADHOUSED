import Foundation

/// The chores that are due today, split by whether they fit into the day.
public struct TodayPlanResult: Sendable, Equatable {
    /// Best to start with first.
    public let planTaskIDs: [UUID]
    /// Too much for today. They're still due, but nobody is reminded of them.
    public let quietDeferredTaskIDs: [UUID]

    public var planIDSet: Set<UUID> { Set(planTaskIDs) }
    public var quietDeferredIDSet: Set<UUID> { Set(quietDeferredTaskIDs) }

    public init(planTaskIDs: [UUID], quietDeferredTaskIDs: [UUID]) {
        self.planTaskIDs = planTaskIDs
        self.quietDeferredTaskIDs = quietDeferredTaskIDs
    }
}

/// Picks what to do next, and what fits into a day.
public enum DayPlanner {
    /// How good a choice a chore is right now. Higher is better.
    ///
    /// What counts is how long it has been waiting, whose it is, and whether it suits today's energy and time.
    public static func score(
        _ task: ChoreTask,
        _ snap: TaskFreshnessSnapshot,
        capacity: DailyCapacity?,
        memberID: UUID?,
        now: Date = .now
    ) -> Double {
        var score = switch snap.stage {
        case .needsAttentionNow: 40.0
        case .dueToday: 30.0
        case .warming: 8.0
        case .fresh: 0.0
        }
        score += max(-10, min(10, -snap.rawFreshnessRatio * 10))
        if snap.isOpenFlexiblePickup { score += 12 }
        if task.isActionable(forMemberID: memberID, at: now) { score += 10 }
        if let capacity {
            score += energyFit(task.energyLevel, capacity.energy)
            if let minutes = capacity.minutesLeft, task.estimatedMinutes > minutes { score -= 50 }
        }
        // Something that keeps being postponed comes up a little sooner, and quick things are easy to start with.
        if task.deferralCount >= 2 { score += 4 }
        if task.estimatedMinutes <= 5 { score += 3 }
        return score
    }

    public static func energyFit(_ taskEnergy: EnergyLevel, _ dailyEnergy: DailyCapacity.Energy) -> Double {
        switch (dailyEnergy, taskEnergy) {
        case (.low, .lowSpoons): 12
        case (.low, .steady): -25
        case (.low, .deepClean): -100
        case (.medium, .lowSpoons): 8
        case (.medium, .steady): 10
        case (.medium, .deepClean): -15
        case (.high, .lowSpoons): 4
        case (.high, .steady): 8
        case (.high, .deepClean): 12
        }
    }

    public static func isEnergyCompatible(_ taskEnergy: EnergyLevel, with dailyEnergy: DailyCapacity.Energy) -> Bool {
        switch dailyEnergy {
        case .low: taskEnergy == .lowSpoons
        case .medium: taskEnergy != .deepClean
        case .high: true
        }
    }

    /// Picks one chore, so nobody has to choose from a list. Falls back to the excluded ones when nothing else is left.
    public static func pickOne(
        from pairs: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)],
        excluding: Set<UUID> = [],
        capacity: DailyCapacity?,
        memberID: UUID?,
        now: Date = .now
    ) -> ChoreTask? {
        let choices = pairs.filter { task, snapshot in
            isWaiting(task, at: now) && (snapshot.isActionableToday || snapshot.isOpenFlexiblePickup)
        }
        let others = choices.filter { !excluding.contains($0.task.id) }
        return ranked(others.isEmpty ? choices : others, capacity: capacity, memberID: memberID, now: now).first?.task
    }

    /// Fills what's left of the day with the chores that suit it best. There's always one to start with, however little
    /// time or energy there is. Once something is done, a day can be full.
    public static func buildTodayPlan(
        from pairs: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)],
        capacity: DailyCapacity,
        memberID: UUID?,
        now: Date = .now
    ) -> TodayPlanResult {
        let due = pairs.filter { task, snapshot in isWaiting(task, at: now) && snapshot.isActionableToday }
        let chores = ranked(due, capacity: capacity, memberID: memberID, now: now).map(\.task)

        var minutesLeft = capacity.minutesLeft ?? .max
        var planned = chores.filter { chore in
            let minutes = max(1, chore.estimatedMinutes)
            guard isEnergyCompatible(chore.energyLevel, with: capacity.energy), minutes <= minutesLeft else { return false }
            minutesLeft -= minutes
            return true
        }
        if planned.isEmpty, capacity.minutesDone == 0 {
            let suitable = chores.filter { isEnergyCompatible($0.energyLevel, with: capacity.energy) }
            let shortest = (suitable.isEmpty ? chores : suitable).min { $0.estimatedMinutes < $1.estimatedMinutes }
            planned = [shortest].compactMap { $0 }
        }
        let plannedIDs = planned.map(\.id)
        return TodayPlanResult(
            planTaskIDs: plannedIDs,
            quietDeferredTaskIDs: chores.map(\.id).filter { !plannedIDs.contains($0) }
        )
    }

    private static func isWaiting(_ chore: ChoreTask, at now: Date) -> Bool {
        !chore.isArchived && !chore.hasActiveUndoGraceWindow(at: now)
    }

    /// Best first. Equally good chores keep the same order every time.
    private static func ranked(
        _ pairs: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)],
        capacity: DailyCapacity?,
        memberID: UUID?,
        now: Date
    ) -> [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)] {
        pairs
            .map { pair in
                let score = score(pair.task, pair.snapshot, capacity: capacity, memberID: memberID, now: now)
                return (pair: pair, score: (score * 1000).rounded())
            }
            .sorted { lhs, rhs in
                let (left, right) = (lhs.pair.task, rhs.pair.task)
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                if left.estimatedMinutes != right.estimatedMinutes { return left.estimatedMinutes < right.estimatedMinutes }
                return left.title == right.title ? left.id.uuidString < right.id.uuidString : left.title < right.title
            }
            .map(\.pair)
    }
}
