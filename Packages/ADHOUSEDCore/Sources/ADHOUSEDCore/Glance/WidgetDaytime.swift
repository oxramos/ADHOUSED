import Foundation

/// The hours someone is up. They decide when a widget has something new to say and how useful it is.
struct WidgetDaytime: Sendable {
    enum Part: Sendable {
        case night
        case day
        /// The last hours before bed, when there's still a chance to get something done.
        case evening
    }

    // All in minutes after midnight.
    private let morning: Int
    private let evening: Int
    private let bedtime: Int

    init(startMinutes: Int, endMinutes: Int) {
        morning = startMinutes
        bedtime = max(startMinutes + 60, endMinutes)
        evening = max(startMinutes, bedtime - 4 * 60)
    }

    func part(of date: Date, calendar: Calendar = .current) -> Part {
        let time = calendar.dateComponents([.hour, .minute], from: date)
        let minutes = (time.hour ?? 0) * 60 + (time.minute ?? 0)
        guard (morning..<bedtime).contains(minutes) else { return .night }
        return minutes < evening ? .day : .evening
    }

    /// Every midnight and every time a new part of the day begins.
    func changes(from start: Date, until end: Date, calendar: Calendar = .current) -> [Date] {
        var changes: [Date] = []
        var day = calendar.startOfDay(for: start)
        while day < end {
            changes.append(day)
            changes += [morning, evening, bedtime].compactMap {
                calendar.date(bySettingHour: $0 / 60 % 24, minute: $0 % 60, second: 0, of: day)
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return changes.filter { $0 > start && $0 < end }
    }
}
