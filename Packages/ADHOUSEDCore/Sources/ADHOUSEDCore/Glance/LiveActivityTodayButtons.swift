#if os(iOS)
import SwiftUI

/// What can be done with the chore that is up. Right after another chore was done, the quiet buttons make room for
/// taking that back, so the row looks the same and nothing moves under a thumb.
struct LiveActivityChoreButtons: View {
    let chore: TodayActivityState.Chore
    let undo: TodayActivityState.FinishedChore?

    var body: some View {
        if let undo {
            HStack(spacing: 4) {
                LiveActivityDoneButton(choreID: chore.id, choreTitle: chore.title, expands: true)
                LiveActivityUndoButton(choreID: undo.id, choreTitle: undo.title)
            }
        } else {
            // The words shrink to symbols one by one. "Done" keeps its word.
            ViewThatFits(in: .horizontal) {
                row(timer: .wordsAndSymbol("Start \(chore.timerMinutes) min", "timer"), later: .words("Later"))
                row(timer: .symbol("timer"), later: .words("Later"))
                row(timer: .symbol("timer"), later: .symbol("clock.arrow.circlepath"))
            }
        }
    }

    private func row(timer: LiveActivityButtonFace, later: LiveActivityButtonFace) -> some View {
        HStack(spacing: 4) {
            LiveActivityDoneButton(choreID: chore.id, choreTitle: chore.title, expands: true)
            LiveActivityButton(
                timer,
                spokenLabel: "Start \(ChorePhrase.spokenDuration(minutes: chore.timerMinutes)) on \(chore.title)",
                kind: .quiet,
                action: StartTimerIntent(taskIDString: chore.id.uuidString, minutes: chore.timerMinutes)
            )
            LiveActivityButton(
                later,
                spokenLabel: "Later: \(chore.title) comes back in 2 hours",
                kind: .quiet,
                action: SnoozeChoreIntent(taskIDString: chore.id.uuidString)
            )
        }
    }
}

/// Completes a chore right where it is shown. The next one takes its place, and undo is offered for a few seconds.
struct LiveActivityDoneButton: View {
    let choreID: UUID
    let choreTitle: String
    var kind = ActionButtonStyle.Kind.primary
    var expands = false

    var body: some View {
        LiveActivityButton(
            .wordsAndSymbol("Done", "checkmark"),
            spokenLabel: "Mark \(choreTitle) done",
            kind: kind,
            expands: expands,
            action: CompleteTaskIntent(taskIDString: choreID.uuidString, fromWidgetUndoable: true)
        )
    }
}

struct LiveActivityUndoButton: View {
    let choreID: UUID
    let choreTitle: String

    var body: some View {
        LiveActivityButton(
            .wordsAndSymbol("Undo", "arrow.uturn.backward"),
            spokenLabel: "Undo \(choreTitle)",
            kind: .quiet,
            action: UndoCompleteTaskIntent(taskIDString: choreID.uuidString)
        )
    }
}

/// Ends a pause early.
struct LiveActivityResumeButton: View {
    var expands = false

    var body: some View {
        LiveActivityButton(
            .words("Resume"),
            spokenLabel: "Resume reminders",
            kind: .secondary,
            expands: expands,
            action: ResumeRemindersIntent()
        )
    }
}
#endif
