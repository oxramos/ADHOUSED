import ADHOUSEDCore
import Foundation

/// When a break starts and ends, worded like `ChorePhrase.moment` with the time of day added.
enum BreakPhrase {
    /// "Until tomorrow at 8:30 AM" once it has started, "Friday at 5:00 PM to Sunday at 8:00 PM" before that.
    static func range(of window: VacationBreakWindow, now: Date = .now, calendar: Calendar = .current) -> String {
        if window.startDate <= now {
            return "Until " + moment(window.endDate, now: now, calendar: calendar)
        }
        let startsToday = calendar.isDate(window.startDate, inSameDayAs: now)
        let endsSameDay = calendar.isDate(window.startDate, inSameDayAs: window.endDate)
        let start = moment(window.startDate, now: now, calendar: calendar)
        let end = endsSameDay ? time(window.endDate) : moment(window.endDate, now: now, calendar: calendar)
        let sentence = (startsToday ? "today at " : "") + start + " to " + end
        return sentence.prefix(1).uppercased() + sentence.dropFirst()
    }

    /// "9:10 PM" for later today, then "tomorrow at 8:30 AM", "Sunday at 8:00 PM" and "Thu, Dec 31 at 8:30 AM".
    static func moment(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: now),
            to: calendar.startOfDay(for: date)
        ).day ?? 0
        return switch days {
        case ...0: time(date)
        case 1: "tomorrow at \(time(date))"
        case 2..<7: "\(date.formatted(.dateTime.weekday(.wide))) at \(time(date))"
        default: "\(date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())) at \(time(date))"
        }
    }

    private static func time(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }
}
