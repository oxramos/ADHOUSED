import ADHOUSEDCore
import SwiftUI

/// What can be done with a running timer, within reach of a thumb.
///
/// "Done" stays where it is when time runs out, and the row above it still adds time, so a tap that was already on
/// its way does what it was meant to do.
struct TimerControls: View {
    let isPaused: Bool
    let isTimeUp: Bool
    let onDone: () -> Void
    let onPartlyDone: () -> Void
    let onPause: () -> Void
    let onAddTime: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            if isTimeUp {
                Button("I did some of it", action: onPartlyDone)
                    .buttonStyle(.ad(.secondary, expands: true))
                Button("5 more minutes", action: onAddTime)
                    .buttonStyle(.ad(.secondary, expands: true))
            } else {
                ViewThatFits(in: .horizontal) {
                    pauseAndAddTime(showsPauseTitle: true)
                    pauseAndAddTime(showsPauseTitle: false)
                }
            }
            Button("Done", action: onDone)
                .buttonStyle(.ad(.primary, size: .large, expands: true))
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }

    private func pauseAndAddTime(showsPauseTitle: Bool) -> some View {
        let title = isPaused ? "Resume" : "Pause"
        let symbol = isPaused ? "play.fill" : "pause.fill"
        return HStack(spacing: 10) {
            Button(action: onPause) {
                if showsPauseTitle {
                    Label(title, systemImage: symbol)
                } else {
                    Image(systemName: symbol)
                }
            }
            .accessibilityLabel(title)
            Button("+5 min", action: onAddTime)
                .accessibilityLabel("Add 5 minutes")
        }
        .buttonStyle(.ad(.secondary, expands: true))
    }
}
