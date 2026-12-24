import Foundation

public struct LearnedDurationInsight: Equatable, Sendable {
    public let taskID: UUID
    public let sampleCount: Int
    public let medianSeconds: Int
    public let suggestedMinutes: Int
    public let currentEstimatedMinutes: Int

    /// "Usually takes you 9 minutes".
    public var summaryBadge: String {
        "Usually takes you \(FocusTimerFormat.minutes(suggestedMinutes))"
    }
}

public struct AdaptiveCadenceSuggestion: Equatable, Sendable {
    /// What made the current rhythm look too tight.
    public enum Basis: Equatable, Sendable {
        case usualRhythm
        case oftenPostponed
    }

    public let taskID: UUID
    public let currentIntervalDays: Int
    public let suggestedIntervalDays: Int
    public let medianActualDays: Int
    public let basis: Basis

    /// "You usually do this every 10 days. Change it from every week?"
    public var promptText: String {
        let current = Self.rhythm(currentIntervalDays)
        return switch basis {
        case .usualRhythm: "You usually do this \(Self.rhythm(medianActualDays)). Change it from \(current)?"
        case .oftenPostponed:
            "This one keeps moving. Change it from \(current) to \(Self.rhythm(suggestedIntervalDays))?"
        }
    }

    private static func rhythm(_ days: Int) -> String {
        ChorePhrase.interval(unit: .days, count: days).lowercased()
    }
}

/// The last seven days, today included.
public struct WeeklyWinsRecap: Equatable, Sendable {
    public let totalWinsThisWeek: Int
    public let partialWinsThisWeek: Int
    public let totalFocusMinutesThisWeek: Int
    public let freshestRoom: RoomCategory?

    /// "12 wins", or a kind word for a week without any.
    public var headline: String {
        totalWinsThisWeek == 0 ? "A quiet week" : ChorePhrase.wins(totalWinsThisWeek)
    }

    /// "This week, about 1 hour 20 minutes". When it's only a few, that gets a kind word too.
    public var subheadline: String {
        guard totalWinsThisWeek > 0 else { return "Whenever you're ready, the next one counts." }
        let summary = "This week, about \(ChorePhrase.roughDuration(minutes: totalFocusMinutesThisWeek))"
        return totalWinsThisWeek <= 3 ? "\(summary). Every one counts." : summary
    }
}

public extension ChorePhrase {
    /// "1 win", "4 wins".
    static func wins(_ count: Int) -> String {
        count == 1 ? "1 win" : "\(count) wins"
    }

    /// "14 minutes", "1 hour 20 minutes". From twenty on it goes in steps of five, because the length of several
    /// chores together is mostly an estimate.
    static func roughDuration(minutes: Int) -> String {
        let rounded = minutes < 20 ? max(1, minutes) : Int((Double(minutes) / 5).rounded()) * 5
        let (hours, rest) = rounded.quotientAndRemainder(dividingBy: 60)
        var parts: [String] = []
        if hours > 0 { parts.append(hours == 1 ? "1 hour" : "\(hours) hours") }
        if rest > 0 { parts.append(FocusTimerFormat.minutes(rest)) }
        return parts.joined(separator: " ")
    }
}

/// How the wins chart groups its bars.
public enum WinsSpan: String, CaseIterable, Identifiable, Sendable {
    /// Today and the six days before it, one day per bar.
    case week
    /// The last four weeks, one week per bar. A week here is seven days ending today, so the last bar always
    /// matches the week's total and never starts over on a Monday.
    case month

    public var id: String { rawValue }

    var barCount: Int { self == .week ? 7 : 4 }
    var daysPerBar: Int { self == .week ? 1 : 7 }
}

/// One bar of the wins chart.
public struct WinsPeriod: Equatable, Identifiable, Sendable {
    public struct Share: Equatable, Sendable {
        /// `nil` for wins without a known person, such as someone who has left the home.
        public let memberID: UUID?
        public let count: Int
    }

    /// The start of the first day.
    public let start: Date
    /// The start of the last day, equal to `start` when the bar is a single day.
    public let lastDay: Date
    public let includesToday: Bool
    /// People with at least one win, always in the same order so nobody is ranked. Unknown people come last.
    public let shares: [Share]

    public var id: Date { start }
    public var total: Int { shares.reduce(0) { $0 + $1.count } }
}

/// What one person did in the last seven days.
public struct MemberHighlights: Equatable, Identifiable, Sendable {
    public let memberID: UUID
    /// The chores they did, the most frequent first.
    public let choreIDs: [UUID]

    public var id: UUID { memberID }
}

/// A day of the history, newest win first.
public struct WinsDay: Identifiable {
    public let start: Date
    public let records: [CompletionRecord]

    public var id: Date { start }
}

/// Facts about everything done so far. A quiet week never makes one of them smaller.
public struct HomeMilestones: Equatable, Sendable {
    public struct MostDoneChore: Equatable, Sendable {
        public let choreID: UUID
        public let count: Int
    }

    public struct FreshStretch: Equatable, Sendable {
        public let room: RoomCategory
        public let days: Int
    }

    public let totalWins: Int
    public let firstWinAt: Date?
    public let mostDoneChore: MostDoneChore?
    /// The longest a room went without any chore waiting past the day it was due.
    public let longestFreshStretch: FreshStretch?
}

public enum InsightsEngine {
    // MARK: Suggestions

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

    /// Suggests a more realistic length when the last few timed runs differ clearly from the chore's estimate:
    /// by at least 40% and two minutes.
    public static func learnedDuration(
        for task: ChoreTask,
        completions: [CompletionRecord]
    ) -> LearnedDurationInsight? {
        let timedSeconds = completions
            .filter { $0.taskID == task.id && !$0.isPartial }
            .sorted { $0.completedAt > $1.completedAt }
            .compactMap(\.sprintSecondsElapsed)
            .filter { $0 >= 30 }
            .prefix(5)

        guard timedSeconds.count >= 3, let medianSeconds = median(timedSeconds.map(Double.init)) else { return nil }
        let suggestedMinutes = max(1, Int((medianSeconds / 60).rounded()))
        let currentMinutes = max(1, task.estimatedMinutes)
        let difference = abs(suggestedMinutes - currentMinutes)
        guard difference >= 2, Double(difference) / Double(currentMinutes) >= 0.4 else { return nil }

        return LearnedDurationInsight(
            taskID: task.id,
            sampleCount: timedSeconds.count,
            medianSeconds: Int(medianSeconds),
            suggestedMinutes: suggestedMinutes,
            currentEstimatedMinutes: currentMinutes
        )
    }

    /// Suggests a slower rhythm when a chore is usually done later than planned, or keeps being postponed.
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

        let currentDays = max(1, Int(task.intervalUnit.approximateDays(count: task.intervalCount).rounded()))
        let doneAt = completions
            .filter { $0.taskID == task.id && !$0.isPartial }
            .map(\.completedAt)
            .sorted()
        // Two completions within half a day are one visit, not a rhythm.
        let gaps = zip(doneAt.dropFirst(), doneAt)
            .map { $0.timeIntervalSince($1) / 86_400 }
            .filter { $0 >= 0.5 }
            .suffix(5)
        if gaps.count >= 2, let medianGap = median(Array(gaps)) {
            let usualDays = max(1, Int(medianGap.rounded()))
            if medianGap >= Double(currentDays) * 1.35, usualDays - currentDays >= 2 {
                return AdaptiveCadenceSuggestion(
                    taskID: task.id,
                    currentIntervalDays: currentDays,
                    suggestedIntervalDays: usualDays,
                    medianActualDays: usualDays,
                    basis: .usualRhythm
                )
            }
        }

        let recentDeferrals = deferrals.count {
            $0.taskID == task.id && now.timeIntervalSince($0.deferredAt) <= 30 * 86_400
        }
        guard recentDeferrals >= 4 else { return nil }
        let suggestedDays = max(currentDays + 2, Int((Double(currentDays) * 1.5).rounded()))
        return AdaptiveCadenceSuggestion(
            taskID: task.id,
            currentIntervalDays: currentDays,
            suggestedIntervalDays: suggestedDays,
            medianActualDays: suggestedDays,
            basis: .oftenPostponed
        )
    }

    private static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }

    // MARK: Wins

    /// Totals for the last seven days. A win without a timer counts with the chore's estimate.
    public static func weeklyWins(
        tasks: [ChoreTask],
        completions: [CompletionRecord],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> WeeklyWinsRecap {
        let weekStart = startOfDay(6, daysBefore: now, calendar: calendar)
        let tasksByID = Dictionary(tasks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let week = completions.filter { $0.completedAt >= weekStart }
        let seconds = week.reduce(0) { total, record in
            if let timed = record.sprintSecondsElapsed, timed > 0 { return total + timed }
            return total + (tasksByID[record.taskID]?.estimatedMinutes ?? 5) * 60
        }

        let rooms = RoomCategory.allCases.map { room in
            let health = FreshnessCalculator.roomHealth(room: room, tasks: tasks, now: now, calendar: calendar)
            return (room: room, health: health)
        }
        let freshestRoom = rooms
            .filter { $0.health.totalCount > 0 }
            .max { $0.health.averageFill < $1.health.averageFill }?
            .room

        return WeeklyWinsRecap(
            totalWinsThisWeek: week.count,
            partialWinsThisWeek: week.count { $0.isPartial },
            totalFocusMinutesThisWeek: Int((Double(seconds) / 60).rounded()),
            freshestRoom: freshestRoom
        )
    }

    /// Wins per bar, oldest first and split by person. Bars without wins are included, so the chart keeps its shape.
    public static func winsByPeriod(
        _ span: WinsSpan,
        completions: [CompletionRecord],
        memberIDs: [UUID],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [WinsPeriod] {
        let starts = (1...span.barCount).reversed().map { bar in
            startOfDay(bar * span.daysPerBar - 1, daysBefore: now, calendar: calendar)
        }
        var counts = Array(repeating: [UUID?: Int](), count: starts.count)
        for record in completions {
            let completedAt = record.completedAt
            // Another person's clock may run a little ahead, so anything later than now still belongs to the last bar.
            guard let bar = starts.lastIndex(where: { $0 <= completedAt }) else { continue }
            let person = record.completedByMemberID.flatMap { memberIDs.contains($0) ? $0 : nil }
            counts[bar][person, default: 0] += 1
        }

        let people = memberIDs.map(Optional.some) + [nil]
        return starts.indices.map { bar in
            let daysToGo = (starts.count - 1 - bar) * span.daysPerBar
            return WinsPeriod(
                start: starts[bar],
                lastDay: startOfDay(daysToGo, daysBefore: now, calendar: calendar),
                includesToday: daysToGo == 0,
                shares: people.compactMap { person in
                    counts[bar][person].map { WinsPeriod.Share(memberID: person, count: $0) }
                }
            )
        }
    }

    /// What each person did in the last seven days, in the order the people are given.
    public static func weeklyHighlights(
        memberIDs: [UUID],
        completions: [CompletionRecord],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [MemberHighlights] {
        let weekStart = startOfDay(6, daysBefore: now, calendar: calendar)
        let week = Dictionary(grouping: completions.filter { $0.completedAt >= weekStart }, by: \.completedByMemberID)
        return memberIDs.map { memberID in
            let byChore = Dictionary(grouping: week[memberID] ?? [], by: \.taskID).map { choreID, records in
                (choreID: choreID, count: records.count, latest: records.map(\.completedAt).max() ?? weekStart)
            }
            let ordered = byChore.sorted { ($0.count, $0.latest) > ($1.count, $1.latest) }
            return MemberHighlights(memberID: memberID, choreIDs: ordered.map(\.choreID))
        }
    }

    /// The latest days that have wins, and whether there are older ones. Expects the newest win first.
    public static func history(
        of completions: some Collection<CompletionRecord>,
        days limit: Int,
        calendar: Calendar = .current
    ) -> (days: [WinsDay], hasOlderDays: Bool) {
        var days: [WinsDay] = []
        var remaining = completions[...]
        while days.count < limit, let newest = remaining.first {
            let start = calendar.startOfDay(for: newest.completedAt)
            let sameDay = Array(remaining.prefix { $0.completedAt >= start })
            days.append(WinsDay(start: start, records: sameDay))
            remaining = remaining.dropFirst(sameDay.count)
        }
        return (days, !remaining.isEmpty)
    }

    /// Where a clock change skips midnight, the day starts later, so this asks again for the first moment of the day.
    private static func startOfDay(_ days: Int, daysBefore now: Date, calendar: Calendar) -> Date {
        let day = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: now)) ?? now
        return calendar.startOfDay(for: day)
    }

    // MARK: Milestones

    /// Reads the whole history, so call it when the history changes rather than on every update.
    /// Partial wins count toward the total only.
    public static func milestones(
        tasks: [ChoreTask],
        completions: [CompletionRecord],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> HomeMilestones {
        var firstWinAt: Date?
        var finishedAt: [UUID: [Date]] = [:]
        for record in completions {
            let completedAt = record.completedAt
            firstWinAt = min(firstWinAt ?? completedAt, completedAt)
            if !record.isPartial { finishedAt[record.taskID, default: []].append(completedAt) }
        }

        // Titles settle ties, so the answer stays the same from one look to the next.
        let mostDone = tasks
            .map { (chore: $0, count: finishedAt[$0.id]?.count ?? 0) }
            .filter { $0.count > 1 }
            .min { ($1.count, $0.chore.title) < ($0.count, $1.chore.title) }

        return HomeMilestones(
            totalWins: completions.count,
            firstWinAt: firstWinAt,
            mostDoneChore: mostDone.map { .init(choreID: $0.chore.id, count: $0.count) },
            longestFreshStretch: longestFreshStretch(tasks: tasks, finishedAt: finishedAt, now: now, calendar: calendar)
        )
    }

    /// Anything shorter isn't worth mentioning.
    private static let shortestNotableStretch = 3

    private static func longestFreshStretch(
        tasks: [ChoreTask],
        finishedAt: [UUID: [Date]],
        now: Date,
        calendar: Calendar
    ) -> HomeMilestones.FreshStretch? {
        let days = DayCounter(today: now, calendar: calendar)
        // A chore for whenever there's time is never due, so it can't make its room less fresh.
        let scheduled = Dictionary(grouping: tasks.filter { !$0.isArchived && !$0.isFlexibleWhenAble }, by: \.room)
        let stretches = RoomCategory.allCases.compactMap { room -> HomeMilestones.FreshStretch? in
            let chores = (scheduled[room] ?? []).map { chore in
                (chore: chore, doneDays: Set((finishedAt[chore.id] ?? []).map(days.number)).sorted())
            }
            guard let firstDay = chores.compactMap(\.doneDays.first).min() else { return nil }
            let fresh = chores
                .map { freshRuns(of: $0.chore, doneDays: $0.doneDays, from: firstDay, days: days) }
                .reduce([firstDay...max(firstDay, 0)], overlaps)
            let longest = fresh.map { $0.upperBound - $0.lowerBound }.max() ?? 0
            return longest >= shortestNotableStretch ? .init(room: room, days: longest) : nil
        }
        return stretches.max { $0.days < $1.days }
    }

    /// The runs of days in which a chore never waited past its due day, going by its current schedule.
    private static func freshRuns(
        of chore: ChoreTask,
        doneDays: [Int],
        from firstDay: Int,
        days: DayCounter
    ) -> [ClosedRange<Int>] {
        // Until it was added, the chore can't have been waiting.
        let addedOn = min(days.number(chore.createdAt), doneDays.first ?? .max)
        let nextDueDay = days.nextDueDay(for: chore)
        var runs = [firstDay...max(firstDay, addedOn)]
        for day in doneDays {
            let dueDay = nextDueDay(day)
            if let current = runs.last, day <= current.upperBound {
                runs[runs.count - 1] = current.lowerBound...max(current.upperBound, dueDay)
            } else {
                runs.append(day...dueDay)
            }
        }
        return runs
    }

    private static func overlaps(_ first: [ClosedRange<Int>], _ second: [ClosedRange<Int>]) -> [ClosedRange<Int>] {
        first.flatMap { a in
            second.compactMap { b in
                a.overlaps(b) ? max(a.lowerBound, b.lowerBound)...min(a.upperBound, b.upperBound) : nil
            }
        }
    }
}

/// Numbers calendar days from today (0) backward and forward, so runs of days are plain integer ranges.
private struct DayCounter {
    private let today: Date
    private let calendar: Calendar

    init(today: Date, calendar: Calendar) {
        self.today = calendar.startOfDay(for: today)
        self.calendar = calendar
    }

    /// Rounding absorbs the hour a clock change adds or takes away.
    func number(_ date: Date) -> Int {
        Int((calendar.startOfDay(for: date).timeIntervalSince(today) / 86_400).rounded())
    }

    /// Turns the day a chore was done into the day it's due again.
    func nextDueDay(for chore: ChoreTask) -> (Int) -> Int {
        switch (chore.scheduleMode, chore.fixedRuleKind) {
        case (.fixedCalendar, .weeklyDays):
            let weekdays = Set(chore.fixedWeekdays)
            let weekdayToday = calendar.component(.weekday, from: today)
            return { day in
                day + ((1...7).first { weekdays.contains(((weekdayToday - 1 + day + $0) % 7 + 7) % 7 + 1) } ?? 7)
            }
        case (.fixedCalendar, .monthlyDay):
            let dayOfMonth = DateComponents(day: chore.fixedDayOfMonth)
            return { day in
                guard let date = calendar.date(byAdding: .day, value: day, to: today),
                      let next = calendar.nextDate(after: date, matching: dayOfMonth, matchingPolicy: .nextTime)
                else { return day }
                return number(next)
            }
        default:
            let interval = Int(chore.intervalUnit.approximateDays(count: chore.intervalCount))
            return { $0 + interval }
        }
    }
}
