#if os(iOS)
import SwiftUI

/// "Done", and what else helps at this point of a chore timer.
struct LiveActivityTimerButtons: View {
    let choreID: UUID
    let choreTitle: String
    let face: FocusTimerActivityState.Face

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(usesWords: true)
            row(usesWords: false)
        }
    }

    private func row(usesWords: Bool) -> some View {
        HStack(spacing: 8) {
            LiveActivityDoneButton(choreID: choreID, choreTitle: choreTitle, expands: true)
            switch face {
            case .running:
                LiveActivityButton(
                    usesWords ? .words("Pause") : .symbol("pause.fill"),
                    spokenLabel: "Pause the timer for \(choreTitle)",
                    kind: .secondary,
                    action: ToggleTimerIntent()
                )
                addTimeButton("+5 min")
            case .paused:
                LiveActivityButton(
                    usesWords ? .words("Resume") : .symbol("play.fill"),
                    spokenLabel: "Resume the timer for \(choreTitle)",
                    kind: .secondary,
                    action: ToggleTimerIntent()
                )
                addTimeButton("+5 min")
            case .timeIsUp:
                addTimeButton(usesWords ? "5 more minutes" : "+5 min")
            case .done:
                EmptyView()
            }
        }
    }

    private func addTimeButton(_ words: String) -> some View {
        LiveActivityButton(
            .words(words),
            spokenLabel: "Add 5 minutes to the timer for \(choreTitle)",
            kind: .secondary,
            action: ExtendTimerIntent(minutes: 5)
        )
    }
}
#endif
