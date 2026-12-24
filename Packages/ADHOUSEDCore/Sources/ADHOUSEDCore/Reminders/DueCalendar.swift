import Foundation

/// Answers when a chore is due, and when someone may be told about it: in the home's daytime hours, outside breaks and
/// pauses, and never before the moment a chore was put off to.
struct DueCalendar {
    let hours: DaytimeHours
    let breaks: [VacationBreakWindow]
    /// Reminders for the whole home rest until then.
    let awayUntil: Date?
    let memberID: UUID?
    let now: Date

    init(
        household: Household?,
        breaks: [VacationBreakWindow],
        memberID: UUID?,
        now: Date,
        calendar: Calendar
    ) {
        hours = DaytimeHours(of: household, calendar: calendar)
        self.breaks = breaks.filter { $0.endDate > now }.sorted { $0.startDate < $1.startDate }
        awayUntil = household?.awayPauseUntil
        self.memberID = memberID
        self.now = now
    }

    var calendar: Calendar { hours.calendar }

    /// The start of today, or of a day after it.
    func day(_ offset: Int) -> Date { calendar.startOfDay(offset, after: now) }

    /// When the pause or break that covers a moment is over, or `nil` when nothing is paused then. One can follow
    /// right after another.
    func pauseEnd(at moment: Date) -> Date? {
        var end = moment
        while let later = (breaks.filter { $0.contains(end) }.map(\.endDate) + [awayUntil].compactMap { $0 })
            .filter({ $0 > end })
            .max() {
            end = later
        }
        return end > moment ? end : nil
    }

    /// Whether a chore will be due, and this person's to do, at a moment from now on.
    func isDue(_ chore: ChoreTask, at moment: Date) -> Bool {
        guard !chore.isArchived,
              chore.scheduleMode != .flexibleWhenAble,
              chore.isActionable(forMemberID: memberID, at: moment) else {
            return false
        }
        let backAt = [chore.pausedUntil, chore.deferredUntilDate].compactMap { $0 }.max() ?? .distantPast
        guard backAt <= moment else { return false }
        if let dueDate = dueDateMovedByBreaks(of: chore, before: moment) {
            return dueDate < calendar.startOfDay(1, after: moment)
        }
        return FreshnessCalculator.snapshot(
            for: chore,
            now: moment,
            activeVacationBreak: Self.noBreak,
            calendar: calendar
        ).isActionableToday
    }

    /// Whether a chore without a due date will be waiting for whoever has a moment, and nobody else has taken it.
    func isOpenWheneverYouCan(_ chore: ChoreTask, at moment: Date) -> Bool {
        guard !chore.isArchived,
              chore.scheduleMode == .flexibleWhenAble,
              !chore.isTaskPaused(at: moment),
              chore.isActionable(forMemberID: memberID, at: moment) else {
            return false
        }
        return FreshnessCalculator.snapshot(
            for: chore,
            now: moment,
            activeVacationBreak: Self.noBreak,
            calendar: calendar
        ).isOpenFlexiblePickup
    }

    /// The stretches of a day in which reminders for a chore may go out. The first one starts at the beginning of the
    /// day, or when the chore is back from a pause. A chore added that day waits one interval, because the person has
    /// just been thinking about it.
    func reminderWindows(for chore: ChoreTask, on day: Date, interval: TimeInterval) -> [DateInterval] {
        var start = [hours.start(of: day), awayUntil, chore.pausedUntil, chore.deferredUntilDate]
            .compactMap { $0 }
            .max() ?? day
        if calendar.isDate(chore.createdAt, inSameDayAs: day) {
            start = max(start, chore.createdAt.addingTimeInterval(interval))
        }
        let end = hours.end(of: day)

        var windows: [DateInterval] = []
        for pause in breaks where pause.endDate > start && pause.startDate <= end {
            // One second early, because a break includes its first moment.
            let lastMoment = pause.startDate.addingTimeInterval(-1)
            if lastMoment >= start { windows.append(DateInterval(start: start, end: lastMoment)) }
            start = pause.endDate
        }
        if start <= end { windows.append(DateInterval(start: start, end: end)) }
        return windows
    }

    /// When a chore is due after breaks that move it, or `nil` when none does. The home only learns about that once a
    /// break is over, but reminders are planned before.
    private func dueDateMovedByBreaks(of chore: ChoreTask, before moment: Date) -> Date? {
        guard chore.scheduleMode == .rollingFromLastDone, let anchor = chore.effectiveFreshnessAnchor else {
            return nil
        }
        let stretches = BreakTime.stretches(
            of: breaks.filter { $0.endDate <= moment },
            besides: breaks.filter { $0.endDate > moment },
            until: moment
        )
        let movedAnchor = stretches.reduce(anchor) { BreakTime.anchor($0, after: $1, calendar: calendar) }
        return movedAnchor == anchor ? nil : calendar.date(chore.intervalDays, daysAfter: movedAnchor)
    }

    /// A break that is long over. Without one, a freshness snapshot falls back to the break in the preferences.
    private static let noBreak = VacationBreakWindow(startDate: .distantPast, endDate: .distantPast)
}
