import Foundation

/// Names for days that have gone by.
enum ChoreDay {
    /// "Today", "Yesterday", "Tuesday", "December 4" or "December 4, 2025".
    static func name(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        let daysAgo = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: date),
            to: calendar.startOfDay(for: now)
        ).day ?? 0
        switch daysAgo {
        case ...0: return "Today"
        case 1: return "Yesterday"
        case 2..<7: return date.formatted(.dateTime.weekday(.wide))
        default:
            let isThisYear = calendar.isDate(date, equalTo: now, toGranularity: .year)
            return date.formatted(isThisYear ? .dateTime.month(.wide).day() : .dateTime.month(.wide).day().year())
        }
    }
}
