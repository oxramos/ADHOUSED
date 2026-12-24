import Foundation

/// Fixed times, so no test depends on when or where it runs.
enum TestTime {
    /// Noon on Thursday, December 24, 2026 in London.
    static let noon = date("2026-12-24 12:00", in: london)

    static let london = calendar(in: "Europe/London")
    static let newYork = calendar(in: "America/New_York")

    static func calendar(in timeZone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: timeZone) ?? .gmt
        calendar.locale = Locale(identifier: "en_US_POSIX")
        return calendar
    }

    /// Reads "2026-12-24 12:00".
    static func date(_ text: String, in calendar: Calendar = london) -> Date {
        let numbers = text.split { !$0.isNumber }.compactMap { Int($0) }
        let components = DateComponents(
            year: numbers[0],
            month: numbers[1],
            day: numbers[2],
            hour: numbers.count > 3 ? numbers[3] : 0,
            minute: numbers.count > 4 ? numbers[4] : 0
        )
        return calendar.date(from: components) ?? .distantPast
    }
}

extension TimeInterval {
    static func minutes(_ count: Double) -> TimeInterval { count * 60 }
    static func hours(_ count: Double) -> TimeInterval { count * 3600 }
    static func days(_ count: Double) -> TimeInterval { count * 86_400 }
}
