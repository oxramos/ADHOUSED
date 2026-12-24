import ADHOUSEDCore
import Foundation
import SwiftData

extension AppSession {
    /// Sends a chore away until exactly this moment, and notes what was in the way.
    func postpone(_ chore: ChoreTask, until date: Date, reason: PostponeReason?, in context: ModelContext) {
        let before = TaskActionService.ScheduleSnapshot(of: chore)
        let isSaved = changeHome(in: context) {
            chore.deferredUntilDate = date
            chore.pausedUntil = date
            chore.deferralCount += 1
            chore.noteEdit()
            context.insert(DeferralEvent(
                taskID: chore.id,
                householdID: chore.householdID,
                deferredByMemberID: ADHOUSEDPreferences.shared.activeMemberID,
                reasonTag: reason?.rawValue ?? "Not today"
            ))
        }
        guard isSaved else { return }
        HapticsEngine.shared.playMechanicalTap()
        offerUndo("\(chore.title) is back \(ChorePhrase.moment(date))", systemImage: "moon.zzz.fill") {
            self.attempt { try TaskActionService.restoreSchedule(before, in: context) }
        }
    }

    /// Changes a chore so that it asks for less, and starts over with counting how often it was moved.
    func makeEasier(
        _ chore: ChoreTask,
        of home: HouseholdSnapshot,
        message: String,
        in context: ModelContext,
        change: (inout ChoreDraft) -> Void
    ) {
        let choreID = chore.id
        let original = ChoreDraft(chore: chore, home: home)
        var draft = original
        change(&draft)
        let scheduleBefore = TaskActionService.ScheduleSnapshot(of: chore)
        let restedUntil = chore.cadenceSuggestionDismissedUntil
        attempt {
            // Saved, or given up, together with the draft.
            chore.deferralCount = 0
            // Suggesting yet another rhythm right after a change would be too much.
            chore.restFromSuggestions()
            try draft.save(onto: chore, changedFrom: original, in: context)
            HapticsEngine.shared.playMechanicalTap()
            offerUndo(message, systemImage: "checkmark.circle.fill") { [draft] in
                self.attempt {
                    context.activeChore(choreID)?.cadenceSuggestionDismissedUntil = restedUntil
                    try original.undo(draft, scheduleBefore: scheduleBefore, in: context)
                }
            }
        }
    }
}
