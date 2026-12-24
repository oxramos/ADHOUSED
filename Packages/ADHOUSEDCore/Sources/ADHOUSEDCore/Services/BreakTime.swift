import Foundation

/// The time chores stand still because of breaks.
enum BreakTime {
    /// The time that breaks which have ended took from chores, in order.
    ///
    /// Two people may have planned the same vacation, so where breaks overlap the time counts once. Time that also belongs
    /// to one of the `others` counts when that one ends.
    static func stretches(
        of ended: [VacationBreakWindow],
        besides others: [VacationBreakWindow],
        until now: Date
    ) -> [DateInterval] {
        let limit = others.filter(\.freezeChoreDecay).map(\.startDate).min() ?? now
        var stretches: [DateInterval] = []
        for window in ended.filter(\.freezeChoreDecay).sorted(by: { $0.startDate < $1.startDate }) {
            let start = max(window.startDate, stretches.last?.end ?? .distantPast)
            let end = min(window.endDate, limit, now)
            // A break that was ended right away is a slip of the finger.
            if end.timeIntervalSince(start) >= 60 { stretches.append(DateInterval(start: start, end: end)) }
        }
        return stretches
    }

    /// From when a chore's interval counts once a break is over: later by as long as the chore waited, or from the end of
    /// the break when it was done during it.
    static func anchor(_ anchor: Date, after stretch: DateInterval, calendar: Calendar) -> Date {
        guard anchor < stretch.start else { return max(anchor, stretch.end) }
        // Whole days stay whole days when the clocks change during the break.
        let waited = calendar.dateComponents([.day, .second], from: stretch.start, to: stretch.end)
        return calendar.date(byAdding: waited, to: anchor) ?? anchor.addingTimeInterval(stretch.duration)
    }
}
