import Foundation

public extension TaskActionService {
    /// Times a chore can be postponed to with one tap.
    enum SnoozePreset: String, CaseIterable, Identifiable, Sendable {
        case inTwoHours
        case thisEvening
        case tomorrowMorning
        case thisWeekend
        case nextWeek

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .inTwoHours: "In 2 hours"
            case .thisEvening: "This evening"
            case .tomorrowMorning: "Tomorrow morning"
            case .thisWeekend: "This weekend"
            case .nextWeek: "Next week"
            }
        }

        public var iconSymbol: String {
            switch self {
            case .inTwoHours: "clock.fill"
            case .thisEvening: "moon.haze.fill"
            case .tomorrowMorning: "sunrise.fill"
            case .thisWeekend: "sofa.fill"
            case .nextWeek: "calendar"
            }
        }
    }

    /// When a postponed chore comes back. Always at a time when the home is awake, and always later than `now`.
    static func resolveSnoozeDate(
        _ preset: SnoozePreset,
        household: Household?,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Date {
        let dayStart = household?.awakeStartMinutes ?? Household.usualDayStart
        let dayEnd = max(dayStart + 60, household?.awakeEndMinutes ?? Household.usualDayEnd)
        func duringTheDay(_ date: Date) -> Date {
            NagSlotPlanner.clampToAwakeWindow(
                date: date,
                awakeStartMinutes: dayStart,
                awakeEndMinutes: dayEnd,
                calendar: calendar
            )
        }
        /// The next morning, from today on, of a day that fits.
        func morning(from firstDay: Int, where fits: (Date) -> Bool) -> Date {
            let mornings = (firstDay...firstDay + 7).map { calendar.time(atMinute: dayStart, $0, after: now) }
            return mornings.first { $0 > now && fits($0) } ?? calendar.time(atMinute: dayStart, 1, after: now)
        }

        switch preset {
        case .inTwoHours:
            return duringTheDay(now.addingTimeInterval(2 * 3600))
        case .thisEvening:
            let evening = calendar.time(atMinute: 18 * 60, after: now)
            // Too late for this evening to be worth waiting for.
            return now < evening.addingTimeInterval(-30 * 60) ? duringTheDay(evening) : morning(from: 1) { _ in true }
        case .tomorrowMorning:
            return morning(from: 1) { _ in true }
        case .thisWeekend:
            return morning(from: 0, where: calendar.isDateInWeekend)
        case .nextWeek:
            return morning(from: 1) { calendar.component(.weekday, from: $0) == 2 }
        }
    }
}
