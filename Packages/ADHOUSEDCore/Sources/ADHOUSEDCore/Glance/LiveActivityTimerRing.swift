#if os(iOS)
import SwiftUI
import WidgetKit

/// A chore's icon in the ring of its timer. While the timer runs, the system empties the ring by itself.
struct LiveActivityTimerRing: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.liveActivitySetting) private var setting
    let iconSymbol: String
    let face: FocusTimerActivityState.Face
    let size: CGFloat

    var body: some View {
        ZStack {
            ring
            if case .paused = face {
                // On a watch and in the closed island nothing else says why the time stands still.
                Image(systemName: "pause.fill")
                    .font(.system(size: size * 0.4, weight: .semibold))
                    .foregroundStyle(theme.secondaryInk)
            } else {
                ChoreGlyph(
                    iconSymbol: setting.icon(iconSymbol, orElse: "timer"),
                    color: theme.primaryInk,
                    size: size * 0.44
                )
            }
        }
        .frame(width: size, height: size)
        .widgetAccentable()
        .accessibilityHidden(true)
    }

    @ViewBuilder private var ring: some View {
        switch face {
        case .running(let span):
            if let frozenTime = setting.frozenTime {
                still(
                    span.upperBound.timeIntervalSince(frozenTime) / span.upperBound.timeIntervalSince(span.lowerBound)
                )
            } else {
                ProgressView(timerInterval: span, countsDown: true) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .progressViewStyle(.circular)
                .tint(theme.accentPrimary)
            }
        case .paused(_, let fraction):
            still(fraction).opacity(0.5)
        case .timeIsUp, .done:
            still(0)
        }
    }

    private func still(_ fraction: Double) -> some View {
        ProgressRing(fraction: fraction, lineWidth: max(2, size * 0.075))
    }
}
#endif
