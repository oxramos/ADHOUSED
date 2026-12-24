import Foundation

/// Decides when chores are due. The app, widgets and reminders all ask here, so they never disagree.
///
/// Intervals are counted in calendar days. A chore that's due a day after it was done at 11 PM is due the next day, even
/// on a night when the clocks change.
public enum FreshnessCalculator {
    /// - Parameter activeVacationBreak: The break to count with, or `nil` for the one in the settings.
    public static func snapshot(
        for task: ChoreTask,
        now: Date = .now,
        activeVacationBreak: VacationBreakWindow? = nil,
        calendar: Calendar = .current
    ) -> TaskFreshnessSnapshot {
        let pause = activeVacationBreak ?? ADHOUSEDPreferences.shared.activeVacationBreak(at: now)
        guard let pause, pause.isActive(at: now) else {
            return ownPause(of: task, around: scheduled(task, now: now, calendar: calendar), now: now)
        }
        // During a break chores stay as they were when it began.
        let frozenAt = pause.freezeChoreDecay ? pause.startDate : now
        let snapshot = ownPause(of: task, around: scheduled(task, now: frozenAt, calendar: calendar), now: now)
        guard pause.freezeChoreDecay, task.scheduleMode == .rollingFromLastDone,
              let anchor = task.effectiveFreshnessAnchor else {
            return snapshot.resting(until: pause.endDate)
        }
        let stretch = DateInterval(start: pause.startDate, end: pause.endDate)
        let anchorAfterwards = BreakTime.anchor(anchor, after: stretch, calendar: calendar)
        let dueAfterwards = calendar.date(task.intervalDays, daysAfter: anchorAfterwards)
        return snapshot.resting(until: max(pause.endDate, dueAfterwards))
    }

    private static func ownPause(
        of chore: ChoreTask,
        around snapshot: TaskFreshnessSnapshot,
        now: Date
    ) -> TaskFreshnessSnapshot {
        guard let end = chore.pausedUntil, end > now else { return snapshot }
        return snapshot.resting(until: end)
    }

    /// What the chore's schedule says, apart from breaks and pauses.
    private static func scheduled(_ chore: ChoreTask, now: Date, calendar: Calendar) -> TaskFreshnessSnapshot {
        let tomorrow = calendar.startOfDay(1, after: now)
        let postponedTo = chore.deferredUntilDate.flatMap { $0 >= tomorrow ? $0 : nil }
        return switch chore.scheduleMode {
        case .rollingFromLastDone: afterInterval(chore, postponedTo: postponedTo, now: now, calendar: calendar)
        case .fixedCalendar: onSetDays(chore, postponedTo: postponedTo, now: now, calendar: calendar)
        case .flexibleWhenAble: whenever(chore, postponedTo: postponedTo, now: now, calendar: calendar)
        }
    }

    // MARK: Some days after it was done

    private static func afterInterval(
        _ chore: ChoreTask,
        postponedTo: Date?,
        now: Date,
        calendar: Calendar
    ) -> TaskFreshnessSnapshot {
        let anchor = chore.effectiveFreshnessAnchor
        // A chore nobody has done yet is due right away.
        let dueDate = anchor.map { calendar.date(chore.intervalDays, daysAfter: $0) } ?? now
        let ratio = anchor.map { 1 - now.progress(from: $0, to: dueDate) } ?? 0
        let fill = min(1, max(0, ratio))

        if let postponedTo {
            return TaskFreshnessSnapshot(
                batteryFill: max(0.28, fill),
                rawFreshnessRatio: ratio,
                stage: .warming,
                dueDate: max(dueDate, postponedTo),
                isDeferredPastToday: true
            )
        }
        if let anchor, calendar.isDate(anchor, inSameDayAs: now) {
            // Fresh for the rest of the day, also when the interval is only a day long.
            return TaskFreshnessSnapshot(
                batteryFill: ratio < 0.8 ? 0.92 : fill,
                rawFreshnessRatio: ratio,
                stage: .fresh,
                dueDate: dueDate
            )
        }
        if ratio <= 0.05 || dueDate < calendar.startOfDay(1, after: now) {
            return TaskFreshnessSnapshot(
                batteryFill: fill,
                rawFreshnessRatio: ratio,
                stage: ratio < -0.05 ? .needsAttentionNow : .dueToday,
                dueDate: dueDate,
                isActionableToday: true
            )
        }
        return TaskFreshnessSnapshot(
            batteryFill: fill,
            rawFreshnessRatio: ratio,
            stage: ratio <= 0.32 ? .warming : .fresh,
            dueDate: dueDate
        )
    }

    // MARK: On set days

    private static func onSetDays(
        _ chore: ChoreTask,
        postponedTo: Date?,
        now: Date,
        calendar: Calendar
    ) -> TaskFreshnessSnapshot {
        if let postponedTo {
            return TaskFreshnessSnapshot(
                batteryFill: 0.3,
                rawFreshnessRatio: 0.3,
                stage: .warming,
                dueDate: postponedTo,
                isDeferredPastToday: true
            )
        }
        let today = calendar.startOfDay(for: now)
        let days = chore.setDays(in: calendar)
        let latest = days.latest(upTo: now)
        let doneAt = chore.effectiveFreshnessAnchor

        // Waiting since the first of its days that went by without the chore being done. Later ones don't pile up.
        let waitingSince = doneAt.map(days.next(after:)) ?? latest
        if waitingSince <= today {
            let isItsDay = latest == today
            return TaskFreshnessSnapshot(
                batteryFill: isItsDay ? 0.12 : 0.04,
                rawFreshnessRatio: isItsDay ? 0 : -0.25,
                stage: isItsDay ? .dueToday : .needsAttentionNow,
                dueDate: waitingSince,
                isActionableToday: true
            )
        }

        let next = days.next(after: now)
        if let doneAt, calendar.isDate(doneAt, inSameDayAs: now) {
            return TaskFreshnessSnapshot(batteryFill: 1, rawFreshnessRatio: 1, stage: .fresh, dueDate: next)
        }
        let ratio = max(0.15, 1 - now.progress(from: latest, to: next))
        return TaskFreshnessSnapshot(
            batteryFill: ratio,
            rawFreshnessRatio: ratio,
            stage: next <= calendar.startOfDay(1, after: now) ? .warming : .fresh,
            dueDate: next
        )
    }

    // MARK: Whenever someone can

    private static func whenever(
        _ chore: ChoreTask,
        postponedTo: Date?,
        now: Date,
        calendar: Calendar
    ) -> TaskFreshnessSnapshot {
        if let postponedTo {
            return TaskFreshnessSnapshot(
                batteryFill: 0.56,
                rawFreshnessRatio: 0.35,
                stage: .warming,
                dueDate: postponedTo,
                isDeferredPastToday: true
            )
        }
        if let doneAt = chore.effectiveFreshnessAnchor {
            let dueDate = calendar.date(chore.intervalDays, daysAfter: doneAt)
            let progress = now.progress(from: doneAt, to: dueDate)
            let isDoneToday = calendar.isDate(doneAt, inSameDayAs: now)
            // Opens again a little early, so there's no rush once it does.
            if isDoneToday || progress < 0.85 {
                let fill = isDoneToday ? 1 : 1 - progress * 0.32
                return TaskFreshnessSnapshot(batteryFill: fill, rawFreshnessRatio: fill, stage: .fresh, dueDate: dueDate)
            }
        }
        return TaskFreshnessSnapshot(
            batteryFill: 0.52,
            rawFreshnessRatio: 0.22,
            stage: .warming,
            dueDate: chore.defaultClaimExpirationDate(from: now, calendar: calendar),
            isOpenFlexiblePickup: true
        )
    }
}

private extension Date {
    /// How much of the time from one date to another has passed: 0 at the start, 1 at the end and more after that.
    func progress(from start: Date, to end: Date) -> Double {
        max(0, timeIntervalSince(start)) / max(1, end.timeIntervalSince(start))
    }
}
