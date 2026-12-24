import Foundation

public struct TaskFreshnessSnapshot: Sendable, Equatable {
    /// Clamped visual battery fill in `0.0 ... 1.0` (`1.0` = sparkling fresh, `0.0` = depleted / due now)
    public let batteryFill: Double
    /// Unclamped freshness ratio (`< 0.0` indicates overdue beyond target interval, used only for priority sorting — never shame counters)
    public let rawFreshnessRatio: Double
    public let stage: FreshnessStage
    public let dueDate: Date
    public let isActionableToday: Bool
    public let isDeferredPastToday: Bool
    /// True when a `.flexibleWhenAble` chore is open in its current cycle ("Up for Grabs" / "Pick Up When Able") without urgent due-today pressure.
    public let isOpenFlexiblePickup: Bool
    /// Human-friendly ADHD time-blindness caption, e.g. `"Done 6d ago · every 7d"` or `"Every Tue · Due Today"`
    public let cadenceSummary: String
    public let shortElapsedBadge: String

    public init(
        batteryFill: Double,
        rawFreshnessRatio: Double,
        stage: FreshnessStage,
        dueDate: Date,
        isActionableToday: Bool,
        isDeferredPastToday: Bool,
        isOpenFlexiblePickup: Bool = false,
        cadenceSummary: String,
        shortElapsedBadge: String
    ) {
        self.batteryFill = batteryFill
        self.rawFreshnessRatio = rawFreshnessRatio
        self.stage = stage
        self.dueDate = dueDate
        self.isActionableToday = isActionableToday
        self.isDeferredPastToday = isDeferredPastToday
        self.isOpenFlexiblePickup = isOpenFlexiblePickup
        self.cadenceSummary = cadenceSummary
        self.shortElapsedBadge = shortElapsedBadge
    }
}

public struct HouseholdMomentumStats: Sendable, Equatable {
    public let completionsLast7Days: Int
    public let completionsLast30Days: Int
    /// Last 7 calendar days (oldest to today), true if at least 1 task was kept fresh that day
    public let recent7DayActivityDots: [Bool]
    public let headline: String

    public init(
        completionsLast7Days: Int,
        completionsLast30Days: Int,
        recent7DayActivityDots: [Bool],
        headline: String
    ) {
        self.completionsLast7Days = completionsLast7Days
        self.completionsLast30Days = completionsLast30Days
        self.recent7DayActivityDots = recent7DayActivityDots
        self.headline = headline
    }
}

public enum FreshnessCalculator {

    public static func snapshot(
        for task: ChoreTask,
        now: Date = .now,
        activeVacationBreak: VacationBreakWindow? = nil,
        calendar: Calendar = .current
    ) -> TaskFreshnessSnapshot {
        let resolvedBreak = activeVacationBreak ?? ADHOUSEDPreferences.shared.activeVacationBreak(at: now)
        let isOnBreak = resolvedBreak?.isActive(at: now) == true
        let evaluationDate: Date = {
            if let brk = resolvedBreak, brk.isActive(at: now), brk.freezeChoreDecay {
                return min(now, brk.startDate)
            }
            return now
        }()

        let startOfToday = calendar.startOfDay(for: evaluationDate)
        let endOfToday = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? evaluationDate

        let deferredPastToday: Bool
        if let deferredUntil = task.deferredUntilDate, deferredUntil >= endOfToday {
            deferredPastToday = true
        } else {
            deferredPastToday = false
        }

        let baseSnapshot: TaskFreshnessSnapshot
        switch task.scheduleMode {
        case .rollingFromLastDone:
            baseSnapshot = rollingSnapshot(
                for: task,
                now: evaluationDate,
                endOfToday: endOfToday,
                deferredPastToday: deferredPastToday,
                calendar: calendar
            )
        case .fixedCalendar:
            baseSnapshot = fixedCalendarSnapshot(
                for: task,
                now: evaluationDate,
                startOfToday: startOfToday,
                endOfToday: endOfToday,
                deferredPastToday: deferredPastToday,
                calendar: calendar
            )
        case .flexibleWhenAble:
            baseSnapshot = flexibleWhenAbleSnapshot(
                for: task,
                now: evaluationDate,
                startOfToday: startOfToday,
                endOfToday: endOfToday,
                deferredPastToday: deferredPastToday,
                calendar: calendar
            )
        }

        // 1. Active Household Vacation / Break Mode pauses chore urgency & notifications
        if isOnBreak, let brk = resolvedBreak {
            let resumeText = formatPauseResumeText(until: brk.endDate, now: now, calendar: calendar)
            return TaskFreshnessSnapshot(
                batteryFill: max(0.36, baseSnapshot.batteryFill),
                rawFreshnessRatio: baseSnapshot.rawFreshnessRatio,
                stage: .warming,
                dueDate: max(baseSnapshot.dueDate, brk.endDate),
                isActionableToday: false,
                isDeferredPastToday: true,
                cadenceSummary: "⏸ \(brk.title) · until \(resumeText)",
                shortElapsedBadge: "On Break"
            )
        }

        // 2. Single-chore custom Date & Time pause
        if let taskPause = task.pausedUntil, taskPause > now {
            let resumeText = formatPauseResumeText(until: taskPause, now: now, calendar: calendar)
            return TaskFreshnessSnapshot(
                batteryFill: max(0.34, baseSnapshot.batteryFill),
                rawFreshnessRatio: baseSnapshot.rawFreshnessRatio,
                stage: .warming,
                dueDate: max(baseSnapshot.dueDate, taskPause),
                isActionableToday: false,
                isDeferredPastToday: true,
                cadenceSummary: "⏸ Paused until \(resumeText)",
                shortElapsedBadge: "Paused"
            )
        }

        return baseSnapshot
    }

    private static func formatPauseResumeText(until date: Date, now: Date, calendar: Calendar) -> String {
        if calendar.isDate(date, inSameDayAs: now) {
            return date.formatted(date: .omitted, time: .shortened)
        }
        return date.formatted(date: .abbreviated, time: .shortened)
    }

    private static func rollingSnapshot(
        for task: ChoreTask,
        now: Date,
        endOfToday: Date,
        deferredPastToday: Bool,
        calendar: Calendar
    ) -> TaskFreshnessSnapshot {
        let targetDays = max(1.0, task.intervalUnit.approximateDays(count: task.intervalCount))
        let targetSeconds = targetDays * 86_400.0
        let satisfactionAnchor = task.effectiveFreshnessAnchor
        let anchorDate = satisfactionAnchor ?? task.createdAt
        let elapsedSeconds = max(0, now.timeIntervalSince(anchorDate))

        // If task has never been satisfied (completed or anchored), treat as due today
        let effectiveRatio: Double
        let computedDueDate: Date
        if satisfactionAnchor == nil {
            effectiveRatio = 0.0
            computedDueDate = now
        } else {
            effectiveRatio = 1.0 - (elapsedSeconds / targetSeconds)
            computedDueDate = anchorDate.addingTimeInterval(targetSeconds)
        }

        let effectiveDueDate: Date
        if deferredPastToday, let deferred = task.deferredUntilDate {
            effectiveDueDate = max(computedDueDate, deferred)
        } else {
            effectiveDueDate = computedDueDate
        }

        let fill = deferredPastToday ? max(0.28, min(1.0, effectiveRatio)) : max(0.0, min(1.0, effectiveRatio))

        let stage: FreshnessStage
        let actionable: Bool

        if deferredPastToday {
            stage = .warming
            actionable = false
        } else if effectiveRatio <= -0.15 {
            stage = .needsAttentionNow
            actionable = true
        } else if effectiveRatio <= 0.05 || effectiveDueDate < endOfToday {
            // If 1-day task was satisfied today already, keep it fresh until tomorrow!
            if let lastDone = task.effectiveFreshnessAnchor, calendar.isDate(lastDone, inSameDayAs: now) {
                stage = .fresh
                actionable = false
            } else {
                stage = effectiveRatio < -0.05 ? .needsAttentionNow : .dueToday
                actionable = true
            }
        } else if effectiveRatio <= 0.32 {
            stage = .warming
            actionable = false
        } else {
            stage = .fresh
            actionable = false
        }

        let intervalText = formatIntervalPhrase(unit: task.intervalUnit, count: task.intervalCount)
        let elapsedPhrase = formatElapsedPhrase(lastDone: task.lastCompletedAt, now: now, calendar: calendar)
        let hasNewerFreshnessAnchor: Bool = {
            guard let anchor = task.freshnessAnchorDate else { return false }
            guard let lastDone = task.lastCompletedAt else { return true }
            return anchor > lastDone
        }()
        let summary: String
        let shortBadge: String
        if deferredPastToday, let deferred = task.deferredUntilDate {
            let daysOut = max(1, calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: deferred)).day ?? 1)
            summary = (daysOut == 1 ? "Paused till tomorrow" : "Scheduled in \(daysOut)d") + " · \(intervalText)"
            shortBadge = daysOut == 1 ? "Tomorrow" : "in \(daysOut)d"
        } else if hasNewerFreshnessAnchor && !actionable {
            let daysOut = max(1, Int(ceil(max(0, effectiveDueDate.timeIntervalSince(now)) / 86_400.0)))
            if task.lastCompletedAt == nil {
                summary = "Ready in \(daysOut)d · \(intervalText)"
            } else {
                summary = "\(elapsedPhrase) · next in \(daysOut)d"
            }
            shortBadge = "in \(daysOut)d"
        } else {
            summary = "\(elapsedPhrase) · \(intervalText)"
            shortBadge = shortElapsedText(lastDone: task.lastCompletedAt, now: now, calendar: calendar)
        }

        let satisfiedToday = task.effectiveFreshnessAnchor.map { calendar.isDate($0, inSameDayAs: now) } ?? false

        return TaskFreshnessSnapshot(
            batteryFill: satisfiedToday && stage == .fresh && effectiveRatio < 0.8 ? 0.92 : fill,
            rawFreshnessRatio: effectiveRatio,
            stage: stage,
            dueDate: effectiveDueDate,
            isActionableToday: actionable,
            isDeferredPastToday: deferredPastToday,
            cadenceSummary: summary,
            shortElapsedBadge: shortBadge
        )
    }

    private static func fixedCalendarSnapshot(
        for task: ChoreTask,
        now: Date,
        startOfToday: Date,
        endOfToday: Date,
        deferredPastToday: Bool,
        calendar: Calendar
    ) -> TaskFreshnessSnapshot {
        let completedToday: Bool = {
            guard let lastSatisfied = task.effectiveFreshnessAnchor else { return false }
            return calendar.isDate(lastSatisfied, inSameDayAs: now)
        }()

        // Find most recent scheduled date <= today and next scheduled date > today
        let mostRecentScheduled = mostRecentFixedOccurrence(for: task, onOrBefore: startOfToday, calendar: calendar)
        let nextScheduled = nextFixedOccurrence(for: task, after: startOfToday, calendar: calendar)

        // Was the most recent scheduled occurrence already satisfied?
        let missedOrDueOccurrenceUnsatisfied: Bool = {
            guard let recent = mostRecentScheduled else { return false }
            guard let lastSatisfied = task.effectiveFreshnessAnchor else { return true }
            return lastSatisfied < recent
        }()

        let isScheduledToday: Bool = {
            guard let recent = mostRecentScheduled else { return false }
            return calendar.isDate(recent, inSameDayAs: startOfToday)
        }()

        let cycleSpan = max(86_400.0, nextScheduled.timeIntervalSince(mostRecentScheduled ?? startOfToday.addingTimeInterval(-7 * 86_400)))
        let scheduleLabel = formatFixedSchedulePhrase(for: task, calendar: calendar)

        if deferredPastToday {
            let deferred = task.deferredUntilDate ?? endOfToday
            let daysOut = max(1, calendar.dateComponents([.day], from: startOfToday, to: calendar.startOfDay(for: deferred)).day ?? 1)
            return TaskFreshnessSnapshot(
                batteryFill: 0.30,
                rawFreshnessRatio: 0.30,
                stage: .warming,
                dueDate: deferred,
                isActionableToday: false,
                isDeferredPastToday: true,
                cadenceSummary: (daysOut == 1 ? "Moved to tomorrow" : "Scheduled in \(daysOut)d") + " · \(scheduleLabel)",
                shortElapsedBadge: daysOut == 1 ? "Tomorrow" : "in \(daysOut)d"
            )
        }

        if !completedToday && missedOrDueOccurrenceUnsatisfied {
            let overdueFlag = !isScheduledToday
            return TaskFreshnessSnapshot(
                batteryFill: overdueFlag ? 0.04 : 0.12,
                rawFreshnessRatio: overdueFlag ? -0.25 : 0.0,
                stage: overdueFlag ? .needsAttentionNow : .dueToday,
                dueDate: mostRecentScheduled ?? startOfToday,
                isActionableToday: true,
                isDeferredPastToday: false,
                cadenceSummary: isScheduledToday ? "\(scheduleLabel) · Due Today" : "\(scheduleLabel) · Ready Now",
                shortElapsedBadge: isScheduledToday ? "Today" : "Ready"
            )
        }

        let remainingSeconds = max(0, nextScheduled.timeIntervalSince(now))
        let ratio = min(1.0, max(0.15, remainingSeconds / cycleSpan))
        let daysUntil = max(1, calendar.dateComponents([.day], from: startOfToday, to: nextScheduled).day ?? 1)
        let stage: FreshnessStage = daysUntil <= 1 ? .warming : .fresh
        let actuallyCompletedToday = task.lastCompletedAt.map { calendar.isDate($0, inSameDayAs: now) } ?? false
        let skippedToday = completedToday && !actuallyCompletedToday

        return TaskFreshnessSnapshot(
            batteryFill: completedToday ? 1.0 : ratio,
            rawFreshnessRatio: completedToday ? 1.0 : ratio,
            stage: stage,
            dueDate: nextScheduled,
            isActionableToday: false,
            isDeferredPastToday: false,
            cadenceSummary: actuallyCompletedToday
                ? "Done today · \(scheduleLabel)"
                : (skippedToday ? "Skipped today · next in \(daysUntil)d" : "\(scheduleLabel) · in \(daysUntil)d"),
            shortElapsedBadge: actuallyCompletedToday ? "Done" : (skippedToday ? "Skipped" : "in \(daysUntil)d")
        )
    }

    private static func flexibleWhenAbleSnapshot(
        for task: ChoreTask,
        now: Date,
        startOfToday: Date,
        endOfToday: Date,
        deferredPastToday: Bool,
        calendar: Calendar
    ) -> TaskFreshnessSnapshot {
        let targetDays = max(1.0, task.intervalUnit.approximateDays(count: task.intervalCount))
        let targetSeconds = targetDays * 86_400.0
        let intervalText = formatIntervalPhrase(unit: task.intervalUnit, count: task.intervalCount)
        let cycleEnd = task.defaultClaimExpirationDate(from: now, calendar: calendar)

        if deferredPastToday {
            return TaskFreshnessSnapshot(
                batteryFill: 0.56,
                rawFreshnessRatio: 0.35,
                stage: .warming,
                dueDate: task.deferredUntilDate ?? endOfToday,
                isActionableToday: false,
                isDeferredPastToday: true,
                isOpenFlexiblePickup: false,
                cadenceSummary: "Paused till tomorrow · When able (\(intervalText))",
                shortElapsedBadge: "Tomorrow"
            )
        }

        if let lastSatisfied = task.effectiveFreshnessAnchor {
            let elapsedSeconds = max(0, now.timeIntervalSince(lastSatisfied))
            let completedToday = calendar.isDate(lastSatisfied, inSameDayAs: now)
            // If completed or skipped within the current cycle window (< 85% of target interval), treat as Done / Fresh
            if completedToday || elapsedSeconds < targetSeconds * 0.85 {
                let ratio = max(0.68, min(1.0, 1.0 - (elapsedSeconds / targetSeconds) * 0.32))
                let elapsedPhrase = task.lastCompletedAt != nil
                    ? formatElapsedPhrase(lastDone: task.lastCompletedAt, now: now, calendar: calendar)
                    : "Skipped this cycle"
                return TaskFreshnessSnapshot(
                    batteryFill: completedToday ? 1.0 : ratio,
                    rawFreshnessRatio: completedToday ? 1.0 : ratio,
                    stage: .fresh,
                    dueDate: lastSatisfied.addingTimeInterval(targetSeconds),
                    isActionableToday: false,
                    isDeferredPastToday: false,
                    isOpenFlexiblePickup: false,
                    cadenceSummary: "\(elapsedPhrase) · When able (\(intervalText))",
                    shortElapsedBadge: completedToday ? "Done" : shortElapsedText(lastDone: task.lastCompletedAt ?? lastSatisfied, now: now, calendar: calendar)
                )
            }
        }

        // Otherwise, the task is open for taking in this cycle — NEVER overdue (.needsAttentionNow) or urgent (.dueToday)!
        let cyclePhrase: String
        if targetDays <= 7 {
            cyclePhrase = "Open this week · Pick up when able"
        } else if targetDays <= 14 {
            cyclePhrase = "Open this 2-week cycle · Pick up when able"
        } else {
            cyclePhrase = "Open this month · Pick up when able"
        }

        return TaskFreshnessSnapshot(
            batteryFill: 0.52,
            rawFreshnessRatio: 0.22,
            stage: .warming,
            dueDate: cycleEnd,
            isActionableToday: false,
            isDeferredPastToday: false,
            isOpenFlexiblePickup: true,
            cadenceSummary: cyclePhrase,
            shortElapsedBadge: "When Able"
        )
    }

    // MARK: - Priority Sorting & Spotlight Selection

    /// Returns all non-archived `.flexibleWhenAble` chores that are currently open for taking / pickup in this cycle.
    public static func openFlexibleChores(
        tasks: [ChoreTask],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)] {
        tasks
            .filter { !$0.isArchived && $0.scheduleMode == .flexibleWhenAble }
            .map { ($0, snapshot(for: $0, now: now, calendar: calendar)) }
            .filter { $0.1.isOpenFlexiblePickup || $0.0.hasActiveUndoGraceWindow(at: now) }
            .sorted { lhs, rhs in
                let lhsUndo = lhs.0.hasActiveUndoGraceWindow(at: now)
                let rhsUndo = rhs.0.hasActiveUndoGraceWindow(at: now)
                if lhsUndo != rhsUndo { return lhsUndo }
                return lhs.0.estimatedMinutes < rhs.0.estimatedMinutes
            }
    }

    /// Active chores with their freshness, most pressing first.
    public static func sortedByUrgency(
        tasks: [ChoreTask],
        forMemberID memberID: UUID?,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)] {
        let pairs = tasks
            .filter { !$0.isArchived }
            .map { (task: $0, snapshot: snapshot(for: $0, now: now, calendar: calendar)) }
        return sortedByUrgency(pairs, forMemberID: memberID, now: now)
    }

    public static func sortedByUrgency(
        _ pairs: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)],
        forMemberID memberID: UUID?,
        now: Date = .now
    ) -> [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)] {
        pairs
            .map { (pair: $0, key: UrgencyKey(task: $0.task, snapshot: $0.snapshot, memberID: memberID, now: now)) }
            .sorted { $0.key < $1.key }
            .map(\.pair)
    }

    /// Reads each chore once and compares plain values, so sorting is fast and the order never flickers between equals.
    private struct UrgencyKey: Comparable {
        /// Chores just completed from a widget stay on top while they can be undone.
        let isSettled: Int
        let isNotDue: Int
        let isForSomeoneElse: Int
        let stage: FreshnessStage
        let freshness: Int
        let minutes: Int
        let title: String

        init(task: ChoreTask, snapshot: TaskFreshnessSnapshot, memberID: UUID?, now: Date) {
            isSettled = task.hasActiveUndoGraceWindow(at: now) ? 0 : 1
            isNotDue = snapshot.isActionableToday ? 0 : 1
            isForSomeoneElse = snapshot.isActionableToday && !task.isActionable(forMemberID: memberID, at: now) ? 1 : 0
            stage = snapshot.stage
            freshness = Int((max(-1000, min(1000, snapshot.rawFreshnessRatio)) * 1000).rounded())
            minutes = task.estimatedMinutes
            title = task.title
        }

        static func < (lhs: UrgencyKey, rhs: UrgencyKey) -> Bool {
            let left = (lhs.isSettled, lhs.isNotDue, lhs.isForSomeoneElse, lhs.stage, lhs.freshness, lhs.minutes)
            let right = (rhs.isSettled, rhs.isNotDue, rhs.isForSomeoneElse, rhs.stage, rhs.freshness, rhs.minutes)
            return left == right ? lhs.title < rhs.title : left < right
        }
    }

    /// Computes room-level average freshness (`0.0 ... 1.0`) and count of due tasks.
    public static func roomHealth(
        room: RoomCategory,
        tasks: [ChoreTask],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> (averageFill: Double, dueCount: Int, totalCount: Int) {
        let roomTasks = tasks.filter { !$0.isArchived && $0.room == room }
        guard !roomTasks.isEmpty else { return (1.0, 0, 0) }
        let snaps = roomTasks.map { snapshot(for: $0, now: now, calendar: calendar) }
        let avg = snaps.map(\.batteryFill).reduce(0, +) / Double(snaps.count)
        let due = snaps.filter(\.isActionableToday).count
        return (avg, due, roomTasks.count)
    }

    /// Shame-free momentum calculation (celebrates cumulative wins, never resets to zero on a missed day).
    public static func momentumStats(
        completions: [CompletionRecord],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> HouseholdMomentumStats {
        let startOfToday = calendar.startOfDay(for: now)
        let sevenDaysAgo = calendar.date(byAdding: .day, value: -6, to: startOfToday) ?? now
        let thirtyDaysAgo = calendar.date(byAdding: .day, value: -29, to: startOfToday) ?? now

        let count7 = completions.filter { $0.completedAt >= sevenDaysAgo }.count
        let count30 = completions.filter { $0.completedAt >= thirtyDaysAgo }.count

        let dots: [Bool] = (-6...0).map { offset in
            guard let dayStart = calendar.date(byAdding: .day, value: offset, to: startOfToday),
                  let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else {
                return false
            }
            return completions.contains { $0.completedAt >= dayStart && $0.completedAt < dayEnd }
        }

        let headline: String
        if count7 == 0 {
            headline = "Ready for an easy win today — zero pressure, start small"
        } else if count7 == 1 {
            headline = "1 chore kept fresh this week · \(count30) in the last 30d"
        } else {
            headline = "\(count7) chores kept fresh this week · \(count30) in 30d"
        }

        return HouseholdMomentumStats(
            completionsLast7Days: count7,
            completionsLast30Days: count30,
            recent7DayActivityDots: dots,
            headline: headline
        )
    }

    // MARK: - Helpers

    private static func mostRecentFixedOccurrence(
        for task: ChoreTask,
        onOrBefore dayStart: Date,
        calendar: Calendar
    ) -> Date? {
        switch task.fixedRuleKind {
        case .weeklyDays:
            let targets = Set(task.fixedWeekdays.isEmpty ? [3] : task.fixedWeekdays)
            for offset in 0...7 {
                guard let candidate = calendar.date(byAdding: .day, value: -offset, to: dayStart) else { continue }
                let weekday = calendar.component(.weekday, from: candidate)
                if targets.contains(weekday) {
                    return candidate
                }
            }
            return dayStart
        case .monthlyDay:
            let targetDay = min(28, max(1, task.fixedDayOfMonth))
            var comps = calendar.dateComponents([.year, .month], from: dayStart)
            comps.day = targetDay
            if let thisMonthDate = calendar.date(from: comps), thisMonthDate <= dayStart {
                return thisMonthDate
            }
            if let prevMonth = calendar.date(byAdding: .month, value: -1, to: dayStart) {
                var prevComps = calendar.dateComponents([.year, .month], from: prevMonth)
                prevComps.day = targetDay
                return calendar.date(from: prevComps)
            }
            return dayStart
        }
    }

    private static func nextFixedOccurrence(
        for task: ChoreTask,
        after dayStart: Date,
        calendar: Calendar
    ) -> Date {
        switch task.fixedRuleKind {
        case .weeklyDays:
            let targets = Set(task.fixedWeekdays.isEmpty ? [3] : task.fixedWeekdays)
            for offset in 1...8 {
                guard let candidate = calendar.date(byAdding: .day, value: offset, to: dayStart) else { continue }
                let weekday = calendar.component(.weekday, from: candidate)
                if targets.contains(weekday) {
                    return candidate
                }
            }
            return calendar.date(byAdding: .day, value: 7, to: dayStart) ?? dayStart
        case .monthlyDay:
            let targetDay = min(28, max(1, task.fixedDayOfMonth))
            var comps = calendar.dateComponents([.year, .month], from: dayStart)
            comps.day = targetDay
            if let thisMonthDate = calendar.date(from: comps), thisMonthDate > dayStart {
                return thisMonthDate
            }
            if let nextMonth = calendar.date(byAdding: .month, value: 1, to: dayStart) {
                var nextComps = calendar.dateComponents([.year, .month], from: nextMonth)
                nextComps.day = targetDay
                if let resolved = calendar.date(from: nextComps) {
                    return resolved
                }
            }
            return calendar.date(byAdding: .day, value: 30, to: dayStart) ?? dayStart
        }
    }

    private static func formatIntervalPhrase(unit: IntervalUnit, count: Int) -> String {
        if unit == .days && count == 1 { return "daily" }
        if unit == .weeks && count == 1 { return "every 7d" }
        let shortUnit: String
        switch unit {
        case .days: shortUnit = "d"
        case .weeks: shortUnit = "w"
        case .months: shortUnit = "mo"
        }
        return "every \(count)\(shortUnit)"
    }

    private static func formatElapsedPhrase(lastDone: Date?, now: Date, calendar: Calendar) -> String {
        guard let lastDone else { return "Ready for first checkoff" }
        if calendar.isDate(lastDone, inSameDayAs: now) {
            return "Done today"
        }
        if calendar.isDateInYesterday(lastDone) {
            return "Done yesterday"
        }
        let startLast = calendar.startOfDay(for: lastDone)
        let startNow = calendar.startOfDay(for: now)
        let days = max(1, calendar.dateComponents([.day], from: startLast, to: startNow).day ?? 1)
        return "Done \(days)d ago"
    }

    private static func shortElapsedText(lastDone: Date?, now: Date, calendar: Calendar) -> String {
        guard let lastDone else { return "Due" }
        if calendar.isDate(lastDone, inSameDayAs: now) { return "Fresh" }
        let startLast = calendar.startOfDay(for: lastDone)
        let startNow = calendar.startOfDay(for: now)
        let days = max(1, calendar.dateComponents([.day], from: startLast, to: startNow).day ?? 1)
        return "\(days)d ago"
    }

    private static func formatFixedSchedulePhrase(for task: ChoreTask, calendar: Calendar) -> String {
        switch task.fixedRuleKind {
        case .weeklyDays:
            let symbols = calendar.shortWeekdaySymbols
            let names = task.fixedWeekdays.compactMap { day -> String? in
                guard (1...7).contains(day) else { return nil }
                return symbols[day - 1]
            }
            return "Every " + (names.isEmpty ? "Tue" : names.joined(separator: "/"))
        case .monthlyDay:
            return "Day \(task.fixedDayOfMonth) monthly"
        }
    }
}
