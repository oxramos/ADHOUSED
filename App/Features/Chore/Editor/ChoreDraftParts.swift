import ADHOUSEDCore
import Foundation

extension ChoreDraft {
    /// When the chore comes around. The choices of every mode are kept, so trying another one loses nothing.
    struct Schedule: Equatable {
        var mode = ScheduleMode.rollingFromLastDone
        var interval = ChoreInterval(count: 1, unit: .weeks)
        var rule = FixedCalendarRuleKind.weeklyDays
        /// Set days of the week, 1 (Sunday) to 7 (Saturday). There is always at least one.
        var weekdays: Set<Int>
        /// Set day of the month, 1 to 28, because every month has those.
        var dayOfMonth: Int

        /// The days offered for "On set days" begin with today's.
        init(startingFrom date: Date, calendar: Calendar = .current) {
            weekdays = [calendar.component(.weekday, from: date)]
            dayOfMonth = min(28, calendar.component(.day, from: date))
        }

        /// Whether both make the chore come around the same way. What the unused modes are set to doesn't count.
        func matches(_ other: Schedule) -> Bool {
            guard mode == other.mode else { return false }
            guard mode == .fixedCalendar else { return interval == other.interval }
            guard rule == other.rule else { return false }
            return rule == .weeklyDays ? weekdays == other.weekdays : dayOfMonth == other.dayOfMonth
        }

        /// Whether one of the set days falls on this date.
        func includes(_ date: Date, calendar: Calendar = .current) -> Bool {
            switch rule {
            case .weeklyDays: weekdays.contains(calendar.component(.weekday, from: date))
            case .monthlyDay: dayOfMonth == calendar.component(.day, from: date)
            }
        }
    }

    struct Reminders: Equatable {
        var isOn = true
        var style = ReminderIntensityTier.gentlePings
        var intervalMinutes = 60
        /// When the alarm rings, in minutes after midnight.
        var alarmMinutes = 20 * 60
    }

    /// Whose job it is. Like the schedule, it remembers the choices of every mode.
    struct Owner: Equatable {
        var mode = AssignmentMode.anyone
        /// The one who always does it.
        var personID: UUID?
        /// The people who take turns. The first one is next.
        var turnOrder: [UUID]

        /// The people it comes down to.
        var memberIDs: [UUID] {
            switch mode {
            case .anyone: []
            case .assigned: personID.map { [$0] } ?? []
            case .alternating: turnOrder
            }
        }

        /// Starts with someone else. The order stays the same.
        mutating func startTurns(with personID: UUID) {
            guard let index = turnOrder.firstIndex(of: personID) else { return }
            turnOrder = turnOrder.rotated(toStartAt: index)
        }

        /// Swaps places with the person before (-1) or after (1).
        mutating func move(_ personID: UUID, by offset: Int) {
            guard let index = turnOrder.firstIndex(of: personID),
                  turnOrder.indices.contains(index + offset) else { return }
            turnOrder.swapAt(index, index + offset)
        }
    }

    /// Where the chore's clock starts.
    struct Start: Equatable {
        var lastDone: Date?
        var lastDoneBy: UUID?
        /// When a chore that hasn't been done yet comes up for the first time. `nil` is as soon as its schedule allows.
        var firstDue: Date?
    }

    struct Step: Identifiable, Equatable {
        var id = UUID()
        var text: String
    }
}
