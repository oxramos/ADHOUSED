import ADHOUSEDCore
import Foundation

/// Minutes after midnight as the date a time picker needs, and back.
enum TimeOfDay {
    static let latest = 23 * 60 + 59

    /// A winter day without a clock change, so every minute of it exists.
    private static let referenceDay = Date(timeIntervalSinceReferenceDate: 0)

    static func date(_ minutes: Int, calendar: Calendar = .current) -> Date {
        let midnight = calendar.startOfDay(for: referenceDay)
        return calendar.date(byAdding: .minute, value: minutes, to: midnight) ?? midnight
    }

    static func minutes(_ date: Date, calendar: Calendar = .current) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    /// "8:30 AM".
    static func text(_ minutes: Int) -> String {
        date(minutes).formatted(date: .omitted, time: .shortened)
    }
}

/// When reminders may arrive, in minutes after midnight. The end is always at least an hour after the start.
struct DaytimeHours: Equatable {
    static let shortest = 60

    let start: Int
    let end: Int

    init(_ household: Household?) {
        let start = household?.awakeStartMinutes ?? 8 * 60 + 30
        let end = household?.awakeEndMinutes ?? 21 * 60 + 30
        self.start = min(max(0, start), TimeOfDay.latest - Self.shortest)
        self.end = min(max(self.start + Self.shortest, end), TimeOfDay.latest)
    }

    /// "8:30 AM to 9:30 PM".
    var summary: String {
        "\(TimeOfDay.text(start)) to \(TimeOfDay.text(end))"
    }
}
