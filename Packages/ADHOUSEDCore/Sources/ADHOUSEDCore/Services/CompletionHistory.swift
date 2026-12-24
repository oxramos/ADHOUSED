import Foundation
import SwiftData

/// Takes completions out of a chore's history without breaking what the later ones remember.
///
/// Every completion notes what the chore looked like before it, so it can be undone. When an older one goes, part of
/// what the next one noted came from it and has to go too.
@MainActor
enum CompletionHistory {
    /// Removes a completion that someone took back on another iPhone. What the chore itself looks like now arrives
    /// with the chore, unless it was also changed here. Then it may still count as done that time.
    static func remove(_ completion: CompletionRecord, in context: ModelContext) throws {
        let later = try completions(of: completion.taskID, after: completion.completedAt, in: context)
        if let chore = try TaskActionService.chore(completion.taskID, in: context) {
            _ = replayTurns(of: chore, without: completion, later: later)
            try takeBackLastDone(completion, of: chore, later: later, in: context)
        }
        forget(completion, in: later)
        context.delete(completion)
    }

    /// Puts a chore back to how it was before a completion and removes the completion. When the chore was done again
    /// since, it stays done.
    static func undo(_ completion: CompletionRecord, of chore: ChoreTask, in context: ModelContext) throws {
        let later = try completions(of: chore.id, after: completion.completedAt, in: context)
        let otherFinish = try completionInBetween(completion, in: context)

        try takeBackLastDone(completion, of: chore, later: later, in: context)
        if !completion.isPartial, later.allSatisfy(\.isPartial) {
            chore.currentTurnIndex = otherFinish.map {
                chore.turnIndex(after: $0.previousTurnIndex, doneBy: $0.completedByMemberID)
            } ?? completion.previousTurnIndex
        } else if let turn = replayTurns(of: chore, without: completion, later: later) {
            chore.currentTurnIndex = turn
        }

        if later.isEmpty {
            let isStillDone = otherFinish != nil
            chore.deferredUntilDate = isStillDone ? nil : completion.previousDeferredUntilDate
            chore.pausedUntil = isStillDone ? nil : completion.previousPausedUntil
            chore.deferralCount = isStillDone ? 0 : completion.previousDeferralCount
            chore.claimedByMemberID = isStillDone ? nil : completion.previousClaimedByMemberID
            chore.claimedExpiresAt = isStillDone ? nil : completion.previousClaimedExpiresAt
            chore.freshnessAnchorDate = isStillDone ? nil : completion.previousFreshnessAnchorDate
        } else {
            forget(completion, in: later)
        }
        chore.totalCompletionsCount = max(0, chore.totalCompletionsCount - 1)
        context.delete(completion)
    }

    /// Two iPhones can finish a chore again without knowing of each other, so more than one completion may have noted the
    /// one that goes.
    private static func forget(_ removed: CompletionRecord, in later: [CompletionRecord]) {
        let affected = removed.isPartial ? later.prefix(1) : later[...]
        affected.forEach { $0.forget(removed) }
    }

    /// Someone may have set by hand when the chore was last done, or finished it again. Then that stays.
    private static func takeBackLastDone(
        _ completion: CompletionRecord,
        of chore: ChoreTask,
        later: [CompletionRecord],
        in context: ModelContext
    ) throws {
        guard !completion.isPartial, chore.lastCompletedAt?.isAbout(completion.completedAt) == true else { return }
        let otherFinish = try later.last { !$0.isPartial } ?? completionInBetween(completion, in: context)
        chore.lastCompletedAt = otherFinish?.completedAt ?? completion.previousLastCompletedAt
        chore.lastCompletedByMemberID = otherFinish.map(\.completedByMemberID) ?? completion.previousLastCompletedByMemberID
    }

    private static func completions(of choreID: UUID, after date: Date, in context: ModelContext) throws -> [CompletionRecord] {
        try context.fetch(FetchDescriptor<CompletionRecord>(
            predicate: #Predicate { $0.taskID == choreID && $0.completedAt > date },
            sortBy: [SortDescriptor(\.completedAt)]
        ))
    }

    /// The latest full completion that `completion` didn't know about, because someone else finished the chore on
    /// another iPhone at about the same time.
    private static func completionInBetween(
        _ completion: CompletionRecord,
        in context: ModelContext
    ) throws -> CompletionRecord? {
        guard !completion.isPartial else { return nil }
        let choreID = completion.taskID
        let date = completion.completedAt
        // Dates lose a fraction of a millisecond in iCloud, so the completion it did know about is at most that far off.
        let known = (completion.previousLastCompletedAt ?? .distantPast).addingTimeInterval(1)
        var earlier = FetchDescriptor<CompletionRecord>(
            predicate: #Predicate {
                $0.taskID == choreID && $0.completedAt < date && $0.completedAt > known && $0.isPartial == false
            },
            sortBy: [SortDescriptor(\.completedAt, order: .reverse)]
        )
        earlier.fetchLimit = 1
        return try context.fetch(earlier).first
    }

    /// Goes through the turns again as if `removed` had never happened, and returns whose turn it is now. Returns
    /// `nil` when nothing changes or when someone changed the turn by hand since, because then that decides.
    private static func replayTurns(
        of chore: ChoreTask,
        without removed: CompletionRecord,
        later: [CompletionRecord]
    ) -> Int? {
        guard !removed.isPartial else { return nil }
        var expected = chore.turnIndex(after: removed.previousTurnIndex, doneBy: removed.completedByMemberID)
        var turn = removed.previousTurnIndex
        for completion in later where !completion.isPartial {
            guard completion.previousTurnIndex == expected else { return nil }
            expected = chore.turnIndex(after: expected, doneBy: completion.completedByMemberID)
            completion.previousTurnIndex = turn
            turn = chore.turnIndex(after: turn, doneBy: completion.completedByMemberID)
        }
        return chore.currentTurnIndex == expected ? turn : nil
    }
}

private extension CompletionRecord {
    /// Replaces what this completion noted about an earlier one with what that one had noted itself.
    func forget(_ earlier: CompletionRecord) {
        if earlier.isPartial {
            // Doing some of a chore moves its freshness to before that moment. Anything later was set afterwards.
            if let anchor = previousFreshnessAnchorDate, anchor < earlier.completedAt {
                previousFreshnessAnchorDate = earlier.previousFreshnessAnchorDate
            }
            return
        }
        guard previousLastCompletedAt?.isAbout(earlier.completedAt) == true else { return }
        previousLastCompletedAt = earlier.previousLastCompletedAt
        previousLastCompletedByMemberID = earlier.previousLastCompletedByMemberID
        // Finishing a chore clears everything below, so whatever is set now came later and stays.
        if previousFreshnessAnchorDate == nil {
            previousFreshnessAnchorDate = earlier.previousFreshnessAnchorDate
        }
        if previousDeferredUntilDate == nil, previousPausedUntil == nil {
            previousDeferredUntilDate = earlier.previousDeferredUntilDate
            previousPausedUntil = earlier.previousPausedUntil
            previousDeferralCount = max(previousDeferralCount, earlier.previousDeferralCount)
        }
        if previousClaimedByMemberID == nil {
            previousClaimedByMemberID = earlier.previousClaimedByMemberID
            previousClaimedExpiresAt = earlier.previousClaimedExpiresAt
        }
    }
}

private extension Date {
    /// Dates lose a fraction of a millisecond in iCloud.
    func isAbout(_ other: Date) -> Bool {
        abs(timeIntervalSince(other)) < 1
    }
}
