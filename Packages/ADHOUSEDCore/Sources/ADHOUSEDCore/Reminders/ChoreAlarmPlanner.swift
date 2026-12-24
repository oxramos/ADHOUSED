import Foundation

/// When a chore's alarm rings next.
struct PlannedChoreAlarm: Equatable, Sendable {
    let choreID: UUID
    let title: String
    let roomTitle: String
    let date: Date
}

enum ChoreAlarmPlanner {
    private static let daysAhead = 7

    /// The next alarm of each chore with the alarm style that is this person's to do. Looks a week ahead, so an alarm
    /// still rings when nobody has opened the app for days.
    static func alarms(for chores: [ChoreTask], due: DueCalendar) -> [PlannedChoreAlarm] {
        chores
            .filter { $0.intensityTier == .cutoffSystemAlarm && $0.remindersEnabled }
            .compactMap { chore in
                (0...daysAhead).lazy
                    .compactMap { ringDate(of: chore, on: due.day($0), due: due) }
                    .first
                    .map {
                        PlannedChoreAlarm(choreID: chore.id, title: chore.title, roomTitle: chore.room.title, date: $0)
                    }
            }
    }

    /// The chosen time, or the end of a pause that covers it when that is still in the daytime of the same day.
    private static func ringDate(of chore: ChoreTask, on day: Date, due: DueCalendar) -> Date? {
        let chosen = due.hours.time(chore.alarmCutoffMinutes, on: day)
        var date = [chosen, chore.pausedUntil, chore.deferredUntilDate].compactMap { $0 }.max() ?? chosen
        if let pauseEnd = due.pauseEnd(at: date) { date = pauseEnd }
        guard date > due.now,
              due.calendar.isDate(date, inSameDayAs: day),
              date == chosen || date <= due.hours.end(of: day),
              due.isDue(chore, at: date) else {
            return nil
        }
        return date
    }
}
