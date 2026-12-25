import ADHOUSEDCore
import SwiftUI

/// The running timer above the tab bar, like a mini player. Tap to open it full screen.
struct TimerAccessory: View {
    let timer: FocusTimerSession
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement
    @Environment(\.adhousedTheme) private var theme
    @Environment(AppSession.self) private var session
    @Environment(FocusTimerController.self) private var controller

    var body: some View {
        HStack(spacing: 12) {
            Button(action: session.openTimer) {
                TimelineView(.periodic(from: timer.startedAt, by: 1)) { timeline in
                    HStack(spacing: 12) {
                        ZStack {
                            ProgressRing(
                                fraction: timer.fractionRemaining(at: timeline.date),
                                color: timer.isTimeUp(at: timeline.date) ? theme.dueNowColor : theme.accentPrimary,
                                lineWidth: 3
                            )
                            ChoreGlyph(iconSymbol: timer.iconSymbol, color: theme.primaryInk, size: 13)
                        }
                        .frame(width: 30, height: 30)

                        VStack(alignment: .leading, spacing: 0) {
                            Text(timer.taskTitle)
                                .themeFont(.subheadlineStrong, in: theme)
                                .foregroundStyle(theme.primaryInk)
                                .lineLimit(1)
                            if placement != .inline {
                                Text(status(at: timeline.date))
                                    .themeFont(.caption, in: theme)
                                    .foregroundStyle(theme.secondaryInk)
                                    .monospacedDigit()
                                    .contentTransition(.numericText(countsDown: true))
                                    .lineLimit(1)
                            }
                        }
                        Spacer(minLength: 4)
                    }
                    .contentShape(Rectangle())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(timer.taskTitle) timer, \(status(at: timeline.date))")
                    .accessibilityHint("Opens the timer")
                }
            }
            .buttonStyle(.plain)

            Button {
                HapticsEngine.shared.playMechanicalTap()
                controller.togglePause()
            } label: {
                Image(systemName: timer.isPaused ? "play.fill" : "pause.fill")
                    .contentTransition(.symbolEffect(.replace))
                    .foregroundStyle(theme.primaryInk)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(timer.isPaused ? "Resume timer" : "Pause timer")
        }
        .padding(.leading, 14)
        .padding(.trailing, 6)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func status(at date: Date) -> String {
        if timer.isTimeUp(at: date) { return "Time's up" }
        let left = FocusTimerFormat.clock(timer.remaining(at: date))
        return timer.isPaused ? "Paused, \(left) left" : "\(left) left"
    }
}
