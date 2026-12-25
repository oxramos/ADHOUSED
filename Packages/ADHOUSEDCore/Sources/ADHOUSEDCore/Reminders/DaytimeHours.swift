import Foundation

/// The hours in which a home wants to hear from the app. Times are looked up on the calendar instead of added up from
/// midnight, so 8:30 stays 8:30 on days when the clocks change.
struct DaytimeHours: Equatable, Sendable {
    let startMinutes: Int
    let endMinutes: Int
    let calendar: Calendar

    init(startMinutes: Int, endMinutes: Int, calendar: Calendar) {
        self.startMinutes = startMinutes
        // A day keeps at least an hour, even when the two times were set the wrong way around.
        self.endMinutes = max(startMinutes + 60, endMinutes)
        self.calendar = calendar
    }

    init(of household: Household?, calendar: Calendar) {
        self.init(
            startMinutes: household?.awakeStartMinutes ?? Household.usualDayStart,
            endMinutes: household?.awakeEndMinutes ?? Household.usualDayEnd,
            calendar: calendar
        )
    }

    func start(of day: Date) -> Date { time(startMinutes, on: day) }

    func end(of day: Date) -> Date { time(endMinutes, on: day) }

    func contains(_ date: Date) -> Bool {
        date >= start(of: date) && date <= end(of: date)
    }

    /// The date itself during the daytime, otherwise the next time a day starts.
    func next(from date: Date) -> Date {
        if date < start(of: date) { return start(of: date) }
        if date > end(of: date) { return start(of: calendar.startOfDay(1, after: date)) }
        return date
    }

    func time(_ minutesAfterMidnight: Int, on day: Date) -> Date {
        calendar.time(atMinute: min(max(0, minutesAfterMidnight), 24 * 60 - 1), after: day)
    }
}
