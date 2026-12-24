import Foundation
import SwiftData

/// "I'll take it": one person says they'll do a chore that's open to anyone. Nobody is notified.
public extension TaskActionService {
    /// Keeps a chore for someone until the end of the week, or longer if the chore's interval is.
    @discardableResult
    static func claimTaskForTaking(
        taskID: UUID,
        byMemberID memberID: UUID?,
        in context: ModelContext,
        now: Date = .now,
        calendar: Calendar = .current
    ) throws -> Bool {
        guard let chore = try chore(taskID, in: context),
              let person = try personAtHand(memberID, in: context) else { return false }
        try save(in: context) {
            chore.claimedByMemberID = person
            chore.claimedExpiresAt = chore.defaultClaimExpirationDate(from: now, calendar: calendar)
            chore.noteEdit(at: now)
        }
        awaitableReconcileAndReloadWidgets(in: context, now: now)
        return true
    }

    /// Opens a chore that someone took to anyone again.
    @discardableResult
    static func releaseTaskClaim(
        taskID: UUID,
        in context: ModelContext,
        now: Date = .now
    ) throws -> Bool {
        guard let chore = try chore(taskID, in: context) else { return false }
        try save(in: context) {
            chore.release()
            chore.noteEdit(at: now)
        }
        awaitableReconcileAndReloadWidgets(in: context, now: now)
        return true
    }

    /// Takes a chore for someone, or opens it to anyone again if they had taken it.
    @discardableResult
    static func toggleTaskClaim(
        taskID: UUID,
        byMemberID memberID: UUID?,
        in context: ModelContext,
        now: Date = .now,
        calendar: Calendar = .current
    ) throws -> Bool {
        guard let chore = try chore(taskID, in: context) else { return false }
        let person = try personAtHand(memberID, in: context)
        return chore.isClaimed(by: person, at: now)
            ? try releaseTaskClaim(taskID: taskID, in: context, now: now)
            : try claimTaskForTaking(taskID: taskID, byMemberID: person, in: context, now: now, calendar: calendar)
    }

    /// Clears what has run out: chores someone took but didn't get to, and Undo buttons on widgets. Also takes people
    /// who don't live here anymore out of chores, which would otherwise wait for them forever.
    ///
    /// None of this counts as an edit, so it never wins over something a person changed on another iPhone.
    /// - Returns: How many chores had something to clear.
    @discardableResult
    static func reconcileExpiredClaims(
        in context: ModelContext,
        now: Date = .now
    ) throws -> Int {
        let livingHere = Set(try people(in: context).map(\.id))
        var cleared = 0
        try save(in: context) {
            for chore in try context.fetch(FetchDescriptor<ChoreTask>()) {
                var changed = dropFormerPeople(from: chore, livingHere: livingHere)
                if let end = chore.claimedExpiresAt, end <= now, chore.claimedByMemberID != nil {
                    chore.release()
                    changed = true
                }
                if let end = chore.pendingUndoExpiresAt, end <= now, chore.pendingUndoCompletionID != nil {
                    chore.pendingUndoCompletionID = nil
                    chore.pendingUndoExpiresAt = nil
                    changed = true
                }
                if changed { cleared += 1 }
            }
        }
        return cleared
    }

    /// Does nothing in a home without people, which only means that they haven't arrived from another iPhone yet.
    @discardableResult
    internal static func dropFormerPeople(from chore: ChoreTask, livingHere: Set<UUID>) -> Bool {
        !livingHere.isEmpty && chore.dropPeople(notIn: livingHere)
    }

    /// The person meant by a button that may not know who uses this iPhone.
    private static func personAtHand(_ memberID: UUID?, in context: ModelContext) throws -> UUID? {
        let livingHere = try people(in: context).map(\.id)
        let wanted = [memberID, ADHOUSEDPreferences.shared.activeMemberID].compactMap { $0 }
        return wanted.first(where: livingHere.contains) ?? livingHere.first ?? wanted.first
    }
}
