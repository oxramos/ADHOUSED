import Foundation

/// The days a chore falls on: some weekdays, or one day of every month.
struct SetDays {
    enum Rule: Equatable {
        /// 1 is Sunday and 7 is Saturday, as in `Calendar`.
        case weekdays(Set<Int>)
        /// Up to 28, because every month has that many days.
        case dayOfMonth(Int)
    }

    let rule: Rule
    let calendar: Calendar

    /// The start of the latest of these days, which can be the day `date` is on.
    func latest(upTo date: Date) -> Date {
        switch rule {
        case .weekdays(let weekdays):
            let days = (0...6).lazy.map { calendar.startOfDay(-$0, after: date) }
            return days.first { isOn(weekdays, $0) } ?? calendar.startOfDay(for: date)
        case .dayOfMonth(let day):
            let thisMonth = startOfDay(day, monthsAway: 0, from: date)
            return thisMonth <= date ? thisMonth : startOfDay(day, monthsAway: -1, from: date)
        }
    }

    /// The start of the first of these days that comes after the day `date` is on.
    func next(after date: Date) -> Date {
        switch rule {
        case .weekdays(let weekdays):
            let days = (1...7).lazy.map { calendar.startOfDay($0, after: date) }
            return days.first { isOn(weekdays, $0) } ?? calendar.startOfDay(7, after: date)
        case .dayOfMonth(let day):
            let thisMonth = startOfDay(day, monthsAway: 0, from: date)
            return thisMonth > date ? thisMonth : startOfDay(day, monthsAway: 1, from: date)
        }
    }

    private func isOn(_ weekdays: Set<Int>, _ day: Date) -> Bool {
        weekdays.contains(calendar.component(.weekday, from: day))
    }

    private func startOfDay(_ day: Int, monthsAway: Int, from date: Date) -> Date {
        let month = calendar.dateInterval(of: .month, for: date)?.start ?? date
        return calendar.startOfDay(day - 1, after: calendar.date(byAdding: .month, value: monthsAway, to: month) ?? month)
    }
}

extension ChoreTask {
    /// The days the chore is on when it has set days. Tuesday if none were ever chosen.
    func setDays(in calendar: Calendar) -> SetDays {
        switch fixedRuleKind {
        case .weeklyDays:
            SetDays(rule: .weekdays(fixedWeekdays.isEmpty ? [3] : Set(fixedWeekdays)), calendar: calendar)
        case .monthlyDay:
            SetDays(rule: .dayOfMonth(min(28, max(1, fixedDayOfMonth))), calendar: calendar)
        }
    }
}
