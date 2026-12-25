import ADHOUSEDCore
import Foundation

extension ChoreTask {
    /// When the chore comes up again if this turn is skipped. Worked out on a copy that is never saved, with the same
    /// rules that count after skipping.
    func nextTurn(skippedAt now: Date, calendar: Calendar = .current) -> Date {
        let copy = ChoreTask(
            householdID: householdID,
            title: title,
            scheduleMode: scheduleMode,
            intervalUnit: intervalUnit,
            intervalCount: intervalCount,
            fixedRuleKind: fixedRuleKind,
            fixedWeekdays: fixedWeekdays,
            fixedDayOfMonth: fixedDayOfMonth,
            lastCompletedAt: lastCompletedAt,
            freshnessAnchorDate: now,
            createdAt: createdAt
        )
        return FreshnessCalculator.snapshot(for: copy, now: now, calendar: calendar).dueDate
    }
}
