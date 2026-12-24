import ADHOUSEDCore
import SwiftData
import SwiftUI

/// The running timer, full screen. Closing it leaves the timer running in the mini player.
struct FocusTimerScreen: View {
    let home: HouseholdSnapshot
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session
    @Environment(FocusTimerController.self) private var controller
    @AppStorage("focusTimer.hidesNumbers") private var hidesNumbers = false
    /// Set when the chore is done, which swaps the countdown for the success moment.
    @State private var finished: FinishedTimer?

    var body: some View {
        NavigationStack {
            ZStack {
                ThemedCanvas()
                content
            }
            .toolbar { toolbar }
        }
        .tint(theme.accentPrimary)
        // The shell's confetti plays behind this screen. This one has to be here before the chore is done.
        .overlay { CompletionCelebration(trigger: session.completionCount) }
        .onChange(of: controller.session?.id, initial: true) { _, id in timerDidChange(to: id) }
        .onChange(of: isChoreGone, initial: true) { _, isGone in
            if isGone { controller.reconcile(in: modelContext) }
        }
        .onChange(of: finished?.isRecorded(in: home)) { wasRecorded, isRecorded in
            if wasRecorded == true && isRecorded == false { resumeAfterUndo() }
        }
    }

    @ViewBuilder
    private var content: some View {
        if let finished {
            TimerFinishedView(finished: finished, home: home) { dismiss() }
                .transition(.opacity)
        } else if let running = controller.session {
            RunningTimerView(
                timer: running,
                hidesNumbers: $hidesNumbers,
                onDone: { finish(isPartial: false) },
                onPartlyDone: { finish(isPartial: true) }
            )
            .transition(.opacity)
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        let isRunning = finished == nil
        ToolbarItem(placement: .topBarLeading) {
            Button("Close", systemImage: "chevron.down") { dismiss() }
                .accessibilityLabel(isRunning ? "Close and keep the timer running" : "Close")
        }
        if isRunning {
            ToolbarItem(placement: .topBarTrailing) {
                TimerMenu(
                    hidesNumbers: $hidesNumbers,
                    onChangeLength: changeLength,
                    onPartlyDone: { finish(isPartial: true) },
                    onStop: stop
                )
            }
        }
    }

    private var chore: ChoreTask? {
        (controller.session?.taskID).flatMap(home.item(for:))?.chore
    }

    /// Deleted or archived somewhere else while its timer runs.
    private var isChoreGone: Bool {
        controller.session != nil && chore == nil
    }

    // MARK: Actions

    private func finish(isPartial: Bool) {
        guard finished == nil, let running = controller.session, let chore else { return }
        withAnimation(.snappy) {
            finished = FinishedTimer(running, of: chore, isPartial: isPartial, in: home)
            if isPartial {
                session.completePartly(chore, in: modelContext)
            } else {
                session.complete(chore, in: modelContext)
            }
        }
        // A timer that still runs means that nothing was saved, so the chore is open and the countdown goes on.
        if controller.session?.id == running.id { finished = nil }
    }

    private func changeLength(to minutes: Int) {
        guard let chore else { return }
        HapticsEngine.shared.playMechanicalTap()
        controller.changeLength(to: minutes, for: chore)
    }

    private func stop() {
        guard let running = controller.session else { return }
        HapticsEngine.shared.playMechanicalTap()
        controller.cancel()
        session.offerUndo("Timer stopped", systemImage: "timer") { [controller, modelContext] in
            guard let chore = modelContext.activeChore(running.taskID) else { return }
            controller.restart(running, for: chore)
        }
    }

    // MARK: Changes from elsewhere

    /// Another timer takes over the screen. When the timer ended somewhere else, there's nothing left to show.
    private func timerDidChange(to id: UUID?) {
        if id != nil {
            withAnimation(.snappy) { finished = nil }
        } else if finished == nil {
            dismiss()
        }
    }

    /// The win was taken back, so the chore isn't done after all.
    private func resumeAfterUndo() {
        guard let undone = finished?.timer else { return }
        if !undone.isTimeUp(), let chore = home.item(for: undone.taskID)?.chore {
            controller.restart(undone, for: chore)
        } else {
            dismiss()
        }
    }
}
