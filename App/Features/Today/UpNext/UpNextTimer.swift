import ADHOUSEDCore
import SwiftUI

/// The timer that's running for the chore on the card: how long is left and which step comes now.
struct UpNextTimer: View {
    let timer: FocusTimerSession
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        // Just after each full second, so rounding never shows the same number twice.
        TimelineView(.periodic(from: timer.countdownInterval.lowerBound.addingTimeInterval(0.01), by: 1)) { timeline in
            countdown(at: timeline.date)
        }
    }

    private func countdown(at date: Date) -> some View {
        HStack(spacing: 12) {
            ring(at: date)
            VStack(alignment: .leading, spacing: 2) {
                Text(status(at: date))
                    .themeFont(.cardTitle, in: theme)
                    .foregroundStyle(theme.primaryInk)
                    .monospacedDigit()
                if let step = timer.nextStep {
                    Text("Now: \(step)")
                        .themeFont(.body, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(at: date))
        .accessibilityAddTraits(.updatesFrequently)
    }

    private func ring(at date: Date) -> some View {
        let isTimeUp = timer.isTimeUp(at: date)
        return ZStack {
            ProgressRing(
                fraction: timer.fractionRemaining(at: date),
                color: isTimeUp ? theme.dueNowColor : theme.accentPrimary,
                lineWidth: 4
            )
            Image(systemName: isTimeUp ? "bell.fill" : (timer.isPaused ? "pause.fill" : "timer"))
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(theme.primaryInk)
        }
        .frame(width: 42, height: 42)
    }

    /// The same words as in the bar above the tabs.
    private func status(at date: Date) -> String {
        if timer.isTimeUp(at: date) { return "Time's up" }
        let left = FocusTimerFormat.clock(timer.remaining(at: date))
        return timer.isPaused ? "Paused, \(left) left" : "\(left) left"
    }

    private func spoken(at date: Date) -> String {
        let time = timer.isTimeUp(at: date)
            ? "Time's up"
            : "\(TimerSpeech.duration(seconds: timer.remaining(at: date))) left\(timer.isPaused ? ", paused" : "")"
        return timer.nextStep.map { "\(time). Now: \($0)" } ?? time
    }
}
