import Foundation

/// What today's Live Activity should be at a given moment.
struct TodayActivityPlan: Equatable, Sendable {
    var state: TodayActivityState
    /// When the content changes its meaning by itself. See `TodayActivityState.phase(isStale:)`.
    var staleDate: Date?
    /// Only a chore to do is worth starting an activity for. Without one there is nothing to add to an empty Lock
    /// Screen.
    var canStart: Bool
    var isFinished: Bool { state.chore == nil }
}

/// The Live Activity that starts by itself when the next day begins.
struct MorningActivityPlan: Equatable, Sendable {
    let start: Date
    let state: TodayActivityState
    let staleDate: Date
    /// Every chore the activity will go through.
    let choreIDs: Set<UUID>
}

/// Picks the chores for today's Live Activity and decides what it says about them.
struct TodayActivityPlanner {
    let chores: [ChoreTask]
    /// Chores this person finished today.
    let doneToday: Set<UUID>
    let due: DueCalendar
    let capacity: DailyCapacity?
    let mode: LiveActivityMode
    /// The chore that has a timer.
    let timedChoreID: UUID?
    let look: LiveActivityLook

    /// During a longer pause the Lock Screen is better off empty.
    private static let longestPause: TimeInterval = 3 * 3600
    /// Someone who opens the app a little before their day starts is up already.
    private static let earlyStart: TimeInterval = 3 * 3600

    /// `nil` means there shouldn't be an activity.
    func plan(following current: TodayActivityState?) -> TodayActivityPlan? {
        let dayEnd = due.hours.end(of: due.now)
        guard mode != .off,
              due.now >= due.hours.start(of: due.now).addingTimeInterval(-Self.earlyStart),
              due.now < dayEnd else {
            return nil
        }
        if let pausedUntil = due.pauseEnd(at: due.now) {
            return pausedPlan(until: pausedUntil, dayEnd: dayEnd, following: current)
        }

        let justFinished = justFinished
        var left = choresLeft(at: due.now)
        var waitingUntil: Date?
        if left.isEmpty, let returning = nextReturn(before: dayEnd) {
            left = returning.chores
            waitingUntil = returning.date
        }
        guard !left.isEmpty || !done.isEmpty else { return nil }

        var state = state(for: left, following: current)
        state.justFinished = justFinished
        state.waitingUntil = waitingUntil
        return TodayActivityPlan(
            state: state,
            staleDate: waitingUntil ?? justFinished?.undoUntil ?? (left.isEmpty ? nil : dayEnd),
            canStart: !left.isEmpty && waitingUntil == nil
        )
    }

    /// For later today when the day hasn't started and nothing is on the Lock Screen yet, otherwise for tomorrow.
    func morningPlan(hasActivityToday: Bool) -> MorningActivityPlan? {
        guard mode != .off else { return nil }
        let startOfToday = due.hours.start(of: due.now)
        let isToday = startOfToday > due.now && !hasActivityToday
        let start = isToday ? startOfToday : due.hours.start(of: due.day(1))
        guard due.pauseEnd(at: start) == nil else { return nil }

        let expected = choresLeft(at: start, capacity: isToday ? capacity : nil)
        guard !expected.isEmpty else { return nil }
        var state = state(for: expected, following: nil)
        if !isToday { state.doneCount = 0 }
        return MorningActivityPlan(
            start: start,
            state: state,
            staleDate: due.hours.end(of: start),
            choreIDs: Set(expected.map(\.task.id))
        )
    }

    // MARK: Chores

    private typealias DueChore = (task: ChoreTask, snapshot: TaskFreshnessSnapshot)

    private func isIncluded(_ chore: ChoreTask) -> Bool {
        switch mode {
        case .off: false
        case .importantOnly: chore.remindersEnabled && chore.intensityTier != .gentlePings
        case .allDueToday: chore.remindersEnabled
        }
    }

    private func choresLeft(at moment: Date) -> [DueChore] {
        choresLeft(at: moment, capacity: capacity)
    }

    private func choresLeft(at moment: Date, capacity: DailyCapacity?) -> [DueChore] {
        TodaysChores(chores, memberID: due.memberID, capacity: capacity, now: moment, calendar: due.calendar)
            .left
            .filter { isIncluded($0.task) && due.isDue($0.task, at: moment) }
    }

    /// The next moment, not far off, at which chores that were put off are due again.
    private func nextReturn(before end: Date) -> (date: Date, chores: [DueChore])? {
        let latest = min(end, due.now.addingTimeInterval(Self.longestPause))
        let dates = chores
            .filter(isIncluded)
            .compactMap { [$0.pausedUntil, $0.deferredUntilDate].compactMap { $0 }.max() }
            .filter { $0 > due.now && $0 < latest }
        for date in Set(dates).sorted() {
            let returning = choresLeft(at: date)
            if !returning.isEmpty { return (date, returning) }
        }
        return nil
    }

    private var done: [ChoreTask] {
        chores.filter { doneToday.contains($0.id) && isIncluded($0) }
    }

    /// Finished from the Lock Screen or a widget a few seconds ago, where the only way back is an undo button.
    private var justFinished: TodayActivityState.FinishedChore? {
        done
            .filter { $0.hasActiveUndoGraceWindow(at: due.now) }
            .compactMap { chore in
                chore.pendingUndoExpiresAt.map { .init(id: chore.id, title: Self.short(chore.title), undoUntil: $0) }
            }
            .max { $0.undoUntil < $1.undoUntil }
    }

    // MARK: Content

    private func pausedPlan(
        until pauseEnd: Date,
        dayEnd: Date,
        following current: TodayActivityState?
    ) -> TodayActivityPlan? {
        guard pauseEnd < min(dayEnd, due.now.addingTimeInterval(Self.longestPause + 60)) else { return nil }
        let left = choresLeft(at: pauseEnd)
        guard !left.isEmpty else { return nil }
        var state = state(for: left, following: current)
        state.pausedUntil = pauseEnd
        return TodayActivityPlan(state: state, staleDate: pauseEnd, canStart: false)
    }

    private func state(for left: [DueChore], following current: TodayActivityState?) -> TodayActivityState {
        let chore = firstChore(of: left, following: current)
        return TodayActivityState(
            chore: chore.map(Self.content),
            remainingCount: left.count,
            doneCount: done.count,
            isOnTimer: chore != nil && chore?.task.id == timedChoreID,
            look: look
        )
    }

    /// The chore on the Lock Screen stays there until it's done or gone, so nothing moves under someone's thumb. One
    /// that was just taken back returns to the front.
    private func firstChore(of left: [DueChore], following current: TodayActivityState?) -> DueChore? {
        let keptIDs = [current?.justFinished?.id, current?.chore?.id].compactMap { $0 }
        return keptIDs.lazy.compactMap { id in left.first { $0.task.id == id } }.first ?? left.first
    }

    private static func content(for chore: DueChore) -> TodayActivityState.Chore {
        let step = chore.task.firstStep.trimmingCharacters(in: .whitespacesAndNewlines)
        return TodayActivityState.Chore(
            id: chore.task.id,
            title: short(chore.task.title),
            iconSymbol: chore.task.iconSymbol,
            room: chore.task.room,
            minutes: chore.task.estimatedMinutes,
            timerMinutes: chore.task.suggestedTimerMinutes,
            // In steps, because a dial that moved by a hair isn't worth an update.
            fill: (chore.snapshot.batteryFill * 20).rounded() / 20,
            stage: chore.snapshot.stage,
            firstStep: step.isEmpty ? nil : short(step)
        )
    }

    /// More than fits on two lines. ActivityKit refuses content larger than 4 KB.
    private static func short(_ text: String) -> String { String(text.prefix(120)) }
}
