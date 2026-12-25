import ADHOUSEDCore
import Foundation

/// A moment a chore can come back, with its day and time spelled out.
struct ReturnTime: Identifiable, Equatable {
    let title: String
    let systemImage: String
    let date: Date
    /// "6:00 PM", "Friday, 8:30 AM" or "Monday, Jan 4, 8:30 AM".
    let details: String

    var id: Date { date }

    /// What makes sense to offer now, soonest first: nothing that has passed, nothing twice, and nothing before the
    /// chore would come up by itself.
    @MainActor
    static func choices(
        after earliest: Date,
        household: Household?,
        now: Date,
        calendar: Calendar = .current
    ) -> [ReturnTime] {
        let morning = wakingTime(on: now, household: household, calendar: calendar)
        var choices = [
            ReturnTime(
                isBeforeNoon(morning, calendar) ? "This morning" : "Later today",
                systemImage: "cup.and.saucer.fill", date: morning, now: now, calendar: calendar
            )
        ]
        for preset in [TaskActionService.SnoozePreset.thisEvening, .tomorrowMorning, .thisWeekend, .nextWeek] {
            let date = TaskActionService.resolveSnoozeDate(preset, household: household, now: now, calendar: calendar)
            // Late in the day, "this evening" already means tomorrow.
            if preset == .thisEvening && !calendar.isDate(date, inSameDayAs: now) { continue }
            // Around the weekend, some of them are the same morning.
            if choices.contains(where: { $0.date == date }) { continue }
            choices.append(ReturnTime(
                title(for: preset, on: date, now: now, calendar: calendar),
                systemImage: preset.iconSymbol, date: date, now: now, calendar: calendar
            ))
        }
        return choices.filter { $0.date > max(now, earliest) }.sorted { $0.date < $1.date }
    }

    /// When the day starts at this home.
    static func wakingTime(on day: Date, household: Household?, calendar: Calendar = .current) -> Date {
        let minutes = household?.awakeStartMinutes ?? 8 * 60 + 30
        return calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day) ?? day
    }

    private init(_ title: String, systemImage: String, date: Date, now: Date, calendar: Calendar) {
        self.title = title
        self.systemImage = systemImage
        self.date = date
        let time = date.formatted(date: .omitted, time: .shortened)
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)
        ).day ?? 0
        details = switch days {
        case ...0: time
        case ...6: "\(date.formatted(.dateTime.weekday(.wide))), \(time)"
        default: "\(date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())), \(time)"
        }
    }

    private static func title(
        for preset: TaskActionService.SnoozePreset,
        on date: Date,
        now: Date,
        calendar: Calendar
    ) -> String {
        switch preset {
        case .tomorrowMorning where !isBeforeNoon(date, calendar): "Tomorrow"
        // On a weekend this can only be the one after.
        case .thisWeekend where calendar.isDateInWeekend(now): "Next weekend"
        default: preset.title
        }
    }

    /// Someone who gets up at noon doesn't have mornings.
    private static func isBeforeNoon(_ date: Date, _ calendar: Calendar) -> Bool {
        calendar.component(.hour, from: date) < 12
    }
}
