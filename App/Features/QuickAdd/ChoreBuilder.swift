import ADHOUSEDCore
import Foundation
import SwiftData

/// Turns what was typed into a chore. It goes through the editor's draft, so "Add chore" and "More options" can never
/// make different chores out of the same words.
@MainActor
enum ChoreBuilder {
    /// Saves a new chore. Reminders, widgets and the other iPhones in the home follow.
    static func add(
        _ typed: QuickAddDraft,
        to home: HouseholdSnapshot,
        in context: ModelContext,
        now: Date = .now
    ) throws -> ChoreTask {
        var draft = typed
        let isDone = typed.firstDue == .justDone
        if isDone { draft.firstDue = .today }

        let chore = try ChoreDraft(draft, home: home).save(onto: nil, changedFrom: nil, in: context, now: now)
        // "I just did it" is a real win, so it goes into the history like any other.
        if isDone {
            _ = try TaskActionService.completeTask(
                taskID: chore.id,
                byMemberID: home.activeMember?.id,
                enableWidgetUndoWindow: false,
                in: context,
                now: now
            )
        }
        return chore
    }
}
