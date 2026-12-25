import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Breaks a chore into small steps with one tap, for when it turns out to be hard to begin. It's only there for
/// chores without steps, and saves what comes back, so the steps are there the next time too.
struct ChoreStepHelp: View {
    let chore: ChoreTask
    let home: HouseholdSnapshot
    @State private var isWriting = false
    /// What was suggested just now.
    @State private var suggested: [String]?
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    var body: some View {
        if isWriting {
            WritingSteps(
                request: SmallStepsRequest(chore: chore.title, room: chore.room),
                onSteps: use,
                onStop: { withAnimation(.snappy) { isWriting = false } }
            )
        } else if hasOwnSteps {
            EmptyView()
        } else if suggested != nil, !chore.timerSteps.isEmpty {
            SuggestedStepsNote(onTryAgain: begin) { save([], message: "Steps removed") }
        } else if StepWriter.isAvailable {
            Button("Break it into small steps", systemImage: "sparkles", action: begin)
                .buttonStyle(.ad(.quiet, size: .small))
        }
    }

    /// Steps that someone wrote or changed are theirs.
    private var hasOwnSteps: Bool {
        !chore.timerSteps.isEmpty && chore.timerSteps != suggested
    }

    private func begin() {
        withAnimation(.snappy) { isWriting = true }
    }

    private func use(_ steps: [String]) {
        withAnimation(.snappy) {
            isWriting = false
            // Someone else in the home may have written their own in the meantime.
            guard !hasOwnSteps else { return }
            suggested = steps
            save(steps, message: "Small steps added")
        }
        AccessibilityNotification.Announcement("\(steps.count) steps added", interrupts: false).post()
    }

    private func save(_ steps: [String], message: String) {
        session.adjust(chore, of: home, message: message, in: modelContext) { draft in
            draft.howToStart = ChoreDraft.HowToStart(steps)
        }
    }
}
