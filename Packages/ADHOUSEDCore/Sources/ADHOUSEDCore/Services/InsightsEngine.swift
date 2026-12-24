import Foundation

public struct LearnedDurationInsight: Equatable, Sendable {
    public let taskID: UUID
    public let sampleCount: Int
    public let medianSeconds: Int
    public let suggestedMinutes: Int
    public let currentEstimatedMinutes: Int

    public var summaryBadge: String {
        "Usually ~\(suggestedMinutes)m for you"
    }
}

public struct AdaptiveCadenceSuggestion: Equatable, Sendable {
    public let taskID: UUID
    public let currentIntervalDays: Int
    public let suggestedIntervalDays: Int
    public let medianActualDays: Int

    public var promptText: String {
        "You usually do this every ~\(medianActualDays)d — switch to every \(suggestedIntervalDays) days?"
    }
}

public struct WeeklyWinsRecap: Equatable, Sendable {
    public struct RoomWin: Equatable, Identifiable, Sendable {
        public var id: String { room.rawValue }
        public let room: RoomCategory
        public let count: Int
    }

    public struct MemberWin: Equatable, Identifiable, Sendable {
        public var id: UUID { memberID }
        public let memberID: UUID
        public let count: Int
    }

    public let totalWinsThisWeek: Int
    public let partialWinsThisWeek: Int
    public let totalFocusMinutesThisWeek: Int
    public let freshestRoom: RoomCategory?
    public let winsByRoom: [RoomWin]
    public let winsByMember: [MemberWin]
    public let headline: String
    public let subheadline: String
}

public enum InsightsEngine {
    /// Both kinds of insight for every chore, reading the history once.
    public static func insights(
        for tasks: [ChoreTask],
        completions: [CompletionRecord],
        deferrals: [DeferralEvent],
        now: Date = .now
    ) -> (learnedDurations: [UUID: LearnedDurationInsight], cadenceSuggestions: [UUID: AdaptiveCadenceSuggestion]) {
        let completionsByChore = Dictionary(grouping: completions, by: \.taskID)
        let deferralsByChore = Dictionary(grouping: deferrals, by: \.taskID)
        var learnedDurations: [UUID: LearnedDurationInsight] = [:]
        var cadenceSuggestions: [UUID: AdaptiveCadenceSuggestion] = [:]
        for task in tasks {
            let history = completionsByChore[task.id] ?? []
            learnedDurations[task.id] = learnedDuration(for: task, completions: history)
            cadenceSuggestions[task.id] = adaptiveCadence(
                for: task,
                completions: history,
                deferrals: deferralsByChore[task.id] ?? [],
                now: now
            )
        }
        return (learnedDurations, cadenceSuggestions)
    }

    /// Analyzes recent timed sprint completions for a chore and surfaces a gentler/more realistic estimate
    /// when the user's median time differs by at least 40% (and >= 2 min) from `task.estimatedMinutes`.
    public static func learnedDuration(
        for task: ChoreTask,
        completions: [CompletionRecord]
    ) -> LearnedDurationInsight? {
        let timedSeconds = completions
            .filter { $0.taskID == task.id && !$0.isPartial }
            .sorted { $0.completedAt > $1.completedAt }
            .compactMap { record -> Int? in
                guard let secs = record.sprintSecondsElapsed, secs >= 30 else { return nil }
                return secs
            }
            .prefix(5)

        let samples = Array(timedSeconds).sorted()
        guard samples.count >= 3 else { return nil }

        let medianSecs: Int
        if samples.count % 2 == 1 {
            medianSecs = samples[samples.count / 2]
        } else {
            medianSecs = (samples[samples.count / 2 - 1] + samples[samples.count / 2]) / 2
        }

        let suggestedMins = max(1, Int(round(Double(medianSecs) / 60.0)))
        let currentMins = max(1, task.estimatedMinutes)
        let delta = abs(suggestedMins - currentMins)
        let ratioDelta = Double(delta) / Double(currentMins)
        guard delta >= 2 && ratioDelta >= 0.40 else { return nil }

        return LearnedDurationInsight(
            taskID: task.id,
            sampleCount: samples.count,
            medianSeconds: medianSecs,
            suggestedMinutes: suggestedMins,
            currentEstimatedMinutes: currentMins
        )
    }

    /// Detects when real-world intervals between completions (or repeated deferrals) show the scheduled
    /// interval is too tight, and offers a one-tap relaxation without guilt.
    public static func adaptiveCadence(
        for task: ChoreTask,
        completions: [CompletionRecord],
        deferrals: [DeferralEvent],
        now: Date = .now
    ) -> AdaptiveCadenceSuggestion? {
        guard task.scheduleMode == .rollingFromLastDone else { return nil }
        if let dismissedUntil = task.cadenceSuggestionDismissedUntil, dismissedUntil > now {
            return nil
        }

        let currentDays = max(1, Int(round(task.intervalUnit.approximateDays(count: task.intervalCount))))
        let fullCompletions = completions
            .filter { $0.taskID == task.id && !$0.isPartial }
            .sorted { $0.completedAt < $1.completedAt }

        if fullCompletions.count >= 3 {
            var gapsInDays: [Double] = []
            for idx in 1..<fullCompletions.count {
                let deltaDays = fullCompletions[idx].completedAt.timeIntervalSince(fullCompletions[idx - 1].completedAt) / 86_400.0
                if deltaDays >= 0.5 {
                    gapsInDays.append(deltaDays)
                }
            }
            let recentGaps = Array(gapsInDays.suffix(5)).sorted()
            if recentGaps.count >= 2 {
                let medianGap: Double
                if recentGaps.count % 2 == 1 {
                    medianGap = recentGaps[recentGaps.count / 2]
                } else {
                    medianGap = (recentGaps[recentGaps.count / 2 - 1] + recentGaps[recentGaps.count / 2]) / 2.0
                }
                let medianDays = max(1, Int(round(medianGap)))
                if medianGap >= Double(currentDays) * 1.35 && (medianDays - currentDays) >= 2 {
                    return AdaptiveCadenceSuggestion(
                        taskID: task.id,
                        currentIntervalDays: currentDays,
                        suggestedIntervalDays: medianDays,
                        medianActualDays: medianDays
                    )
                }
            }
        }

        let recentDeferrals = deferrals.filter {
            $0.taskID == task.id && now.timeIntervalSince($0.deferredAt) <= 30 * 86_400
        }
        if recentDeferrals.count >= 4 {
            let suggested = max(currentDays + 2, Int(round(Double(currentDays) * 1.5)))
            return AdaptiveCadenceSuggestion(
                taskID: task.id,
                currentIntervalDays: currentDays,
                suggestedIntervalDays: suggested,
                medianActualDays: suggested
            )
        }

        return nil
    }

    /// Generates a shame-free 7-day recap celebrating wins, partial progress, focus time, and freshest room.
    public static func weeklyWins(
        tasks: [ChoreTask],
        completions: [CompletionRecord],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> WeeklyWinsRecap {
        let startOfToday = calendar.startOfDay(for: now)
        let sevenDaysAgo = calendar.date(byAdding: .day, value: -6, to: startOfToday) ?? now
        let tasksByID = Dictionary(tasks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        let weekRecords = completions.filter { $0.completedAt >= sevenDaysAgo }
        let totalWins = weekRecords.count
        let partialWins = weekRecords.filter(\.isPartial).count

        var totalSeconds = 0
        var roomCounts: [RoomCategory: Int] = [:]
        var memberCounts: [UUID: Int] = [:]

        for rec in weekRecords {
            let task = tasksByID[rec.taskID]
            if let secs = rec.sprintSecondsElapsed, secs > 0 {
                totalSeconds += secs
            } else {
                totalSeconds += (task?.estimatedMinutes ?? 5) * 60
            }
            if let room = task?.room {
                roomCounts[room, default: 0] += 1
            }
            if let memberID = rec.completedByMemberID {
                memberCounts[memberID, default: 0] += 1
            }
        }

        let winsByRoom = roomCounts
            .map { WeeklyWinsRecap.RoomWin(room: $0.key, count: $0.value) }
            .sorted { $0.count > $1.count }

        let winsByMember = memberCounts
            .map { WeeklyWinsRecap.MemberWin(memberID: $0.key, count: $0.value) }
            .sorted { $0.count > $1.count }

        let activeTasks = tasks.filter { !$0.isArchived }
        var bestRoom: RoomCategory? = nil
        var bestFill = -1.0
        for room in RoomCategory.allCases {
            let health = FreshnessCalculator.roomHealth(room: room, tasks: activeTasks, now: now, calendar: calendar)
            if health.totalCount > 0 && health.averageFill > bestFill {
                bestFill = health.averageFill
                bestRoom = room
            }
        }

        let focusMinutes = max(0, Int(round(Double(totalSeconds) / 60.0)))
        let headline: String
        let subheadline: String
        if totalWins == 0 {
            headline = "A fresh week waiting whenever you are"
            subheadline = "Zero pressure — even a 2-minute start counts as a win here."
        } else if partialWins > 0 {
            headline = "\(totalWins) wins this week (incl. \(partialWins) partial)"
            subheadline = "~\(focusMinutes) min of care put into your home — every bit helps."
        } else {
            headline = "\(totalWins) \(totalWins == 1 ? "win" : "wins") kept fresh this week"
            subheadline = "~\(focusMinutes) min invested in your space."
        }

        return WeeklyWinsRecap(
            totalWinsThisWeek: totalWins,
            partialWinsThisWeek: partialWins,
            totalFocusMinutesThisWeek: focusMinutes,
            freshestRoom: bestRoom,
            winsByRoom: winsByRoom,
            winsByMember: winsByMember,
            headline: headline,
            subheadline: subheadline
        )
    }
}
