import Foundation
import SwiftData

/// Finishing chores, wholly or partly, and taking that back.
public extension TaskActionService {
    /// Marks a chore done and passes the turn on. Also ends the chore's timer and keeps the time spent.
    ///
    /// A second tap by the same person within a minute returns the first completion. An impatient double tap on a
    /// widget isn't doing the chore twice.
    @discardableResult
    static func completeTask(
        taskID: UUID,
        byMemberID memberID: UUID?,
        enableWidgetUndoWindow: Bool,
        sprintSecondsElapsed: Int? = nil,
        in context: ModelContext,
        now: Date = .now
    ) throws -> CompletionRecord? {
        guard let chore = try chore(taskID, in: context) else { return nil }
        let doneBy = memberID ?? ADHOUSEDPreferences.shared.activeMemberID ?? chore.responsibleMemberID(at: now)
        var completion = try repeatedTap(on: chore, by: doneBy, isPartial: false, in: context, now: now)

        try save(in: context) {
            if completion == nil {
                let new = try addCompletion(
                    of: chore, by: doneBy, secondsSpent: sprintSecondsElapsed, isPartial: false, in: context, now: now
                )
                chore.lastCompletedAt = now
                chore.lastCompletedByMemberID = doneBy
                chore.freshnessAnchorDate = nil
                chore.clearPostponement()
                chore.release()
                chore.currentTurnIndex = chore.turnIndex(after: chore.currentTurnIndex, doneBy: doneBy)
                chore.noteEdit(at: now)
                chore.pendingUndoCompletionID = nil
                chore.pendingUndoExpiresAt = nil
                completion = new
            }
            if enableWidgetUndoWindow {
                chore.pendingUndoCompletionID = completion?.id
                chore.pendingUndoExpiresAt = now.addingTimeInterval(widgetUndoGraceSeconds)
            }
        }
        _ = FocusTimerController.shared.finish(choreID: chore.id, now: now)
        awaitableReconcileAndReloadWidgets(in: context, now: now)
        return completion
    }

    /// Notes that some of a chore got done. It comes back sooner than after finishing it: after half its interval, or
    /// tomorrow when it's on set days, daily, or open whenever someone can. It stays the same person's turn.
    @discardableResult
    static func completeTaskPartially(
        taskID: UUID,
        byMemberID memberID: UUID?,
        sprintSecondsElapsed: Int? = nil,
        in context: ModelContext,
        now: Date = .now,
        calendar: Calendar = .current
    ) throws -> CompletionRecord? {
        guard let chore = try chore(taskID, in: context) else { return nil }
        let doneBy = memberID ?? ADHOUSEDPreferences.shared.activeMemberID ?? chore.responsibleMemberID(at: now)
        var completion = try repeatedTap(on: chore, by: doneBy, isPartial: true, in: context, now: now)

        if completion == nil {
            let dayStart = try home(in: context)?.awakeStartMinutes ?? Household.usualDayStart
            let tomorrow = calendar.time(atMinute: dayStart, 1, after: now)
            try save(in: context) {
                completion = try addCompletion(
                    of: chore, by: doneBy, secondsSpent: sprintSecondsElapsed, isPartial: true, in: context, now: now
                )
                chore.clearPostponement()
                switch chore.scheduleMode {
                case .rollingFromLastDone:
                    let fullInterval = calendar.date(byAdding: .day, value: chore.intervalDays, to: now) ?? now
                    chore.freshnessAnchorDate = now.addingTimeInterval(now.timeIntervalSince(fullInterval) / 2)
                    if chore.intervalDays == 1 { chore.deferredUntilDate = tomorrow }
                case .fixedCalendar, .flexibleWhenAble:
                    chore.deferredUntilDate = tomorrow
                    chore.pausedUntil = tomorrow
                }
                chore.noteEdit(at: now)
                chore.pendingUndoCompletionID = nil
                chore.pendingUndoExpiresAt = nil
            }
        }
        _ = FocusTimerController.shared.finish(choreID: chore.id, now: now)
        awaitableReconcileAndReloadWidgets(in: context, now: now)
        return completion
    }

    /// Takes back a completion: the given one, the one a widget still offers to undo, or else the latest. A chore that
    /// was done again since stays done. Returns false when there is nothing to take back.
    @discardableResult
    static func undoLastCompletion(
        taskID: UUID,
        explicitCompletionID: UUID? = nil,
        in context: ModelContext,
        now: Date = .now
    ) throws -> Bool {
        let chore = try chore(taskID, in: context)
        let completions = try context.fetch(FetchDescriptor<CompletionRecord>(
            predicate: #Predicate { $0.taskID == taskID },
            sortBy: [SortDescriptor(\.completedAt, order: .reverse)]
        ))
        let wanted = explicitCompletionID ?? chore?.pendingUndoCompletionID
        guard let completion = wanted.map({ id in completions.first { $0.id == id } }) ?? completions.first else {
            return false
        }

        let removal = RemovalLog.Entry(id: completion.id, subject: .completion, date: now)
        try save(in: context) {
            // Earlier versions deleted chores without their history, so there may be nothing but the completion.
            guard let chore else {
                context.delete(completion)
                return
            }
            if chore.pendingUndoCompletionID == completion.id {
                chore.pendingUndoCompletionID = nil
                chore.pendingUndoExpiresAt = nil
            }
            try CompletionHistory.undo(completion, of: chore, in: context)
            chore.noteEdit(at: now)
        }
        RemovalLog.current.add([removal], now: now)
        awaitableReconcileAndReloadWidgets(in: context, now: now)
        return true
    }

    /// Adds an entry to the history that remembers what the chore looks like now, so it can be undone.
    private static func addCompletion(
        of chore: ChoreTask,
        by memberID: UUID?,
        secondsSpent: Int?,
        isPartial: Bool,
        in context: ModelContext,
        now: Date
    ) throws -> CompletionRecord {
        // The turn can only move on to someone who lives here.
        try dropFormerPeople(from: chore, livingHere: Set(people(in: context).map(\.id)))
        let timer = FocusTimerController.shared.session.flatMap { $0.taskID == chore.id ? $0 : nil }
        let completion = CompletionRecord(
            taskID: chore.id,
            householdID: chore.householdID,
            completedAt: now,
            completedByMemberID: memberID,
            previousLastCompletedAt: chore.lastCompletedAt,
            previousLastCompletedByMemberID: chore.lastCompletedByMemberID,
            previousTurnIndex: chore.currentTurnIndex,
            previousDeferredUntilDate: chore.deferredUntilDate,
            previousClaimedByMemberID: chore.claimedByMemberID,
            previousClaimedExpiresAt: chore.claimedExpiresAt,
            previousDeferralCount: chore.deferralCount,
            previousFreshnessAnchorDate: chore.freshnessAnchorDate,
            previousPausedUntil: chore.pausedUntil,
            sprintSecondsElapsed: secondsSpent ?? timer?.activeSeconds(at: now),
            isPartial: isPartial
        )
        context.insert(completion)
        chore.totalCompletionsCount += 1
        return completion
    }

    /// What the same person noted about the same chore moments ago.
    private static func repeatedTap(
        on chore: ChoreTask,
        by memberID: UUID?,
        isPartial: Bool,
        in context: ModelContext,
        now: Date
    ) throws -> CompletionRecord? {
        let choreID = chore.id
        let (from, to) = (now.addingTimeInterval(-60), now.addingTimeInterval(60))
        let nearby = try context.fetch(FetchDescriptor<CompletionRecord>(
            predicate: #Predicate { $0.taskID == choreID && $0.completedAt > from && $0.completedAt < to }
        ))
        return nearby.first { $0.isPartial == isPartial && $0.completedByMemberID == memberID }
    }
}
