import Foundation

/// Plain-language facts about a chore, worded the same way in the app, widgets and Live Activities.
public enum ChorePhrase {
    /// "Every day", "Every 2 weeks", "Every Tue and Fri", "On day 15 of each month", "Every 2 weeks, when you can".
    public static func schedule(for chore: ChoreTask, calendar: Calendar = .current) -> String {
        switch chore.scheduleMode {
        case .rollingFromLastDone:
            return interval(unit: chore.intervalUnit, count: chore.intervalCount)
        case .flexibleWhenAble:
            return interval(unit: chore.intervalUnit, count: chore.intervalCount) + ", when you can"
        case .fixedCalendar:
            switch chore.fixedRuleKind {
            case .weeklyDays:
                return weekdays(chore.fixedWeekdays, calendar: calendar)
            case .monthlyDay:
                return "On day \(chore.fixedDayOfMonth) of each month"
            }
        }
    }

    /// "Every day", "Every week" (also for 7 days), "Every 3 weeks", "Every 2 months".
    public static func interval(unit: IntervalUnit, count: Int) -> String {
        if unit == .days, count >= 7, count.isMultiple(of: 7) {
            return interval(unit: .weeks, count: count / 7)
        }
        return count <= 1 ? "Every \(unit.singularLabel)" : "Every \(count) \(unit.pluralLabel)"
    }

    /// "Every Mon, Wed and Fri", or "Every day", "Every weekday" and "Every weekend".
    public static func weekdays(_ days: [Int], calendar: Calendar = .current) -> String {
        let days = days.filter { (1...7).contains($0) }
        return switch Set(days) {
        case []: "No days chosen"
        case [1, 2, 3, 4, 5, 6, 7]: "Every day"
        case [2, 3, 4, 5, 6]: "Every weekday"
        case [1, 7]: "Every weekend"
        default: "Every " + days.map { calendar.shortWeekdaySymbols[$0 - 1] }.formatted(.list(type: .and))
        }
    }

    /// "Done today", "Done yesterday", "Done 6 days ago" or "Not done yet".
    public static func lastDone(_ date: Date?, now: Date = .now, calendar: Calendar = .current) -> String {
        guard let date else { return "Not done yet" }
        switch days(from: date, to: now, calendar: calendar) {
        case ...0: return "Done today"
        case 1: return "Done yesterday"
        case let days: return "Done \(days) days ago"
        }
    }

    /// When it's the chore's turn: "Due today", "Ready since Tuesday", "Due in 3 days", "Paused until 6:00 PM".
    public static func due(
        for chore: ChoreTask,
        freshness: TaskFreshnessSnapshot,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> String {
        if let pausedUntil = chore.pausedUntil, pausedUntil > now {
            return "Back " + moment(pausedUntil, now: now, calendar: calendar)
        }
        if freshness.isOpenFlexiblePickup { return "Whenever you can" }
        if freshness.isActionableToday {
            guard freshness.stage == .needsAttentionNow else { return "Due today" }
            let waited = days(from: freshness.dueDate, to: now, calendar: calendar)
            if chore.effectiveFreshnessAnchor == nil || waited < 1 { return "Due today" }
            if waited < 7 {
                return "Ready since \(freshness.dueDate.formatted(.dateTime.weekday(.wide)))"
            }
            return "Ready for a while"
        }
        if chore.lastCompletedAt.map({ calendar.isDate($0, inSameDayAs: now) }) == true { return "Done today" }
        switch days(from: now, to: freshness.dueDate, calendar: calendar) {
        case ...0: return "Due later today"
        case 1: return "Due tomorrow"
        case let days where days < 14: return "Due in \(days) days"
        default: return "Due \(freshness.dueDate.formatted(.dateTime.month(.abbreviated).day()))"
        }
    }

    /// "at 6:00 PM", "tomorrow", "on Saturday" or "on Jan 12".
    public static func moment(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        switch days(from: now, to: date, calendar: calendar) {
        case ...0: "at \(date.formatted(date: .omitted, time: .shortened))"
        case 1: "tomorrow"
        case let days where days < 7: "on \(date.formatted(.dateTime.weekday(.wide)))"
        default: "on \(date.formatted(.dateTime.month(.abbreviated).day()))"
        }
    }

    /// "1 chore", "4 chores".
    public static func chores(_ count: Int) -> String {
        count == 1 ? "1 chore" : "\(count) chores"
    }

    /// "5 min", "1 hr", "1 hr 20 min".
    public static func duration(minutes: Int) -> String {
        guard minutes >= 60 else { return "\(minutes) min" }
        let rest = minutes % 60
        return rest == 0 ? "\(minutes / 60) hr" : "\(minutes / 60) hr \(rest) min"
    }

    /// The same length written out for VoiceOver.
    public static func spokenDuration(minutes: Int) -> String {
        Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .wide))
    }

    private static func days(from start: Date, to end: Date, calendar: Calendar) -> Int {
        calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: start),
            to: calendar.startOfDay(for: end)
        ).day ?? 0
    }
}
