import Foundation

/// Days and times of day the way a person counts them. When the clocks change a day has 23 or 25 hours, so adding
/// multiples of 24 hours would land an hour off, or on the wrong day.
extension Calendar {
    /// The start of the day that comes `days` after the one `date` falls on.
    func startOfDay(_ days: Int, after date: Date) -> Date {
        let today = startOfDay(for: date)
        guard let day = self.date(byAdding: .day, value: days, to: today) else {
            return today.addingTimeInterval(Double(days) * 86_400)
        }
        return startOfDay(for: day)
    }

    /// The same time of day some days later.
    func date(_ days: Int, daysAfter date: Date) -> Date {
        self.date(byAdding: .day, value: days, to: date) ?? date.addingTimeInterval(Double(days) * 86_400)
    }

    /// A time of day, in minutes since midnight, on the day that comes `days` after the one `date` falls on.
    func time(atMinute minute: Int, _ days: Int = 0, after date: Date) -> Date {
        let day = startOfDay(days, after: date)
        return self.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day)
            ?? day.addingTimeInterval(Double(minute) * 60)
    }
}
