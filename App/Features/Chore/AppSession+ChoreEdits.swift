import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Changes to what a chore is, made in the editor or with one tap in its details. Everything except deleting can
/// be undone.
extension AppSession {
    /// - Returns: Whether it was saved, so the editor knows if it can close.
    func saveNewChore(_ draft: ChoreDraft, in context: ModelContext) -> Bool {
        var isSaved = false
        attempt {
            let chore = try draft.saveAsNewChore(in: context)
            let choreID = chore.id
            isSaved = true
            HapticsEngine.shared.playMechanicalTap()
            offerUndo("\(chore.title) added", systemImage: "plus.circle.fill") {
                self.attempt { try TaskActionService.deleteChore(taskID: choreID, in: context) }
            }
        }
        return isSaved
    }

    /// - Parameters:
    ///   - original: The chore as it was when editing began.
    ///   - message: What to say about it, when "saved" would be too vague.
    @discardableResult
    func saveEdit(
        _ draft: ChoreDraft,
        of chore: ChoreTask,
        from original: ChoreDraft,
        message: String? = nil,
        in context: ModelContext
    ) -> Bool {
        var isSaved = false
        attempt {
            let before = TaskActionService.ScheduleSnapshot(of: chore)
            try draft.save(onto: chore, changedFrom: original, in: context)
            isSaved = true
            HapticsEngine.shared.playMechanicalTap()
            offerUndo(message ?? "\(chore.title) saved", systemImage: "checkmark.circle.fill") {
                self.attempt { try original.undo(draft, scheduleBefore: before, in: context) }
            }
        }
        return isSaved
    }

    /// Makes one small change without opening the editor.
    func adjust(
        _ chore: ChoreTask,
        of home: HouseholdSnapshot,
        message: String,
        in context: ModelContext,
        change: (inout ChoreDraft) -> Void
    ) {
        let original = ChoreDraft(chore: chore, home: home)
        var draft = original
        change(&draft)
        saveEdit(draft, of: chore, from: original, message: message, in: context)
    }

    /// Deletes a chore together with its history. Call this once nothing on screen shows the chore any more:
    /// a deleted chore can't be read.
    func deleteForGood(_ choreID: UUID, in context: ModelContext) {
        attempt {
            try TaskActionService.deleteChore(taskID: choreID, in: context)
        }
    }
}
