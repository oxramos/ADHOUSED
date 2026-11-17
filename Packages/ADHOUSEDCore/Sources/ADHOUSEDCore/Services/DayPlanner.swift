import Foundation

public struct TodayPlanResult: Sendable, Equatable {
    public let planTaskIDs: [UUID]
    public let quietDeferredTaskIDs: [UUID]

    public var planIDSet: Set<UUID> { Set(planTaskIDs) }
    public var quietDeferredIDSet: Set<UUID> { Set(quietDeferredTaskIDs) }

    public init(planTaskIDs: [UUID], quietDeferredTaskIDs: [UUID]) {
        self.planTaskIDs = planTaskIDs
        self.quietDeferredTaskIDs = quietDeferredTaskIDs
    }
}

public enum DayPlanner {
    /// Higher score = better next chore right now.
    /// Balances urgency, fit to today's energy & time capacity, ownership, and gentle resurfacing.
    public static func score(
        _ task: ChoreTask,
        _ snap: TaskFreshnessSnapshot,
        capacity: DailyCapacity?,
        memberID: UUID?,
        now: Date = .now
    ) -> Double {
        var s = 0.0

        switch snap.stage {
        case .needsAttentionNow: s += 40
        case .dueToday: s += 30
        case .warming: s += 8
        case .fresh: s += 0
        }

        if snap.isOpenFlexiblePickup {
            s += 12
        }

        s += max(-10.0, min(10.0, -snap.rawFreshnessRatio * 10.0))

        if task.isActionable(forMemberID: memberID, at: now) {
            s += 10
        }

        if let cap = capacity {
            s += energyFit(task.energyLevel, cap.energy)
            if let mins = cap.minutesAvailable, task.estimatedMinutes > mins {
                s -= 50
            }
        }

        if task.deferralCount >= 2 {
            s += 4
        }

        // Slight bias toward quick 2-5 minute wins to reduce initiation friction
        if task.estimatedMinutes <= 5 {
            s += 3
        }

        return s
    }

    public static func energyFit(_ taskEnergy: EnergyLevel, _ dailyEnergy: DailyCapacity.Energy) -> Double {
        switch (dailyEnergy, taskEnergy) {
        case (.low, .lowSpoons): return 12
        case (.low, .steady): return -25
        case (.low, .deepClean): return -100
        case (.medium, .lowSpoons): return 8
        case (.medium, .steady): return 10
        case (.medium, .deepClean): return -15
        case (.high, .lowSpoons): return 4
        case (.high, .steady): return 8
        case (.high, .deepClean): return 12
        }
    }

    public static func isEnergyCompatible(_ taskEnergy: EnergyLevel, with dailyEnergy: DailyCapacity.Energy) -> Bool {
        switch dailyEnergy {
        case .low: return taskEnergy == .lowSpoons
        case .medium: return taskEnergy != .deepClean
        case .high: return true
        }
    }

    /// Picks a single focus chore to defeat decision paralysis.
    public static func pickOne(
        from pairs: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)],
        excluding: Set<UUID> = [],
        capacity: DailyCapacity?,
        memberID: UUID?,
        now: Date = .now
    ) -> ChoreTask? {
        let candidates = pairs.filter { pair in
            !pair.task.isArchived &&
            !pair.task.hasActiveUndoGraceWindow(at: now) &&
            (pair.snapshot.isActionableToday || pair.snapshot.isOpenFlexiblePickup)
        }
        guard !candidates.isEmpty else { return nil }

        let nonExcluded = candidates.filter { !excluding.contains($0.task.id) }
        let pool = nonExcluded.isEmpty ? candidates : nonExcluded

        return pool.max { lhs, rhs in
            let lScore = score(lhs.task, lhs.snapshot, capacity: capacity, memberID: memberID, now: now)
            let rScore = score(rhs.task, rhs.snapshot, capacity: capacity, memberID: memberID, now: now)
            if abs(lScore - rScore) > 0.001 {
                return lScore < rScore
            }
            if lhs.task.estimatedMinutes != rhs.task.estimatedMinutes {
                return lhs.task.estimatedMinutes > rhs.task.estimatedMinutes
            }
            return lhs.task.title > rhs.task.title
        }?.task
    }

    /// Packs actionable chores into today's energy & minute budget; items left out are quietly silenced for today.
    public static func buildTodayPlan(
        from pairs: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)],
        capacity: DailyCapacity,
        memberID: UUID?,
        now: Date = .now
    ) -> TodayPlanResult {
        let actionable = pairs.filter { pair in
            !pair.task.isArchived &&
            pair.snapshot.isActionableToday &&
            !pair.task.hasActiveUndoGraceWindow(at: now)
        }

        let ranked = actionable.sorted { lhs, rhs in
            let lScore = score(lhs.task, lhs.snapshot, capacity: capacity, memberID: memberID, now: now)
            let rScore = score(rhs.task, rhs.snapshot, capacity: capacity, memberID: memberID, now: now)
            if abs(lScore - rScore) > 0.001 {
                return lScore > rScore
            }
            return lhs.task.estimatedMinutes < rhs.task.estimatedMinutes
        }

        var planIDs: [UUID] = []
        var deferredIDs: [UUID] = []
        var usedMinutes = 0

        for pair in ranked {
            let task = pair.task
            let mins = max(1, task.estimatedMinutes)
            let energyOK = isEnergyCompatible(task.energyLevel, with: capacity.energy)

            if !energyOK {
                deferredIDs.append(task.id)
                continue
            }

            if let budget = capacity.minutesAvailable {
                if usedMinutes + mins <= budget {
                    planIDs.append(task.id)
                    usedMinutes += mins
                } else {
                    deferredIDs.append(task.id)
                }
            } else {
                planIDs.append(task.id)
                usedMinutes += mins
            }
        }

        // If a tight budget excluded every single chore, fall back to the shortest energy-compatible (or shortest overall) task so Today's Plan still offers 1 clear win.
        if planIDs.isEmpty, !ranked.isEmpty {
            let fallback = ranked
                .filter { isEnergyCompatible($0.task.energyLevel, with: capacity.energy) }
                .min(by: { $0.task.estimatedMinutes < $1.task.estimatedMinutes })
                ?? ranked.min(by: { $0.task.estimatedMinutes < $1.task.estimatedMinutes })
            if let fallback {
                planIDs = [fallback.task.id]
                deferredIDs = ranked.map(\.task.id).filter { $0 != fallback.task.id }
            }
        }

        return TodayPlanResult(planTaskIDs: planIDs, quietDeferredTaskIDs: deferredIDs)
    }
}
