#if os(iOS)
import SwiftUI

/// The time left on a chore timer. The system counts it down by itself.
struct LiveActivityCountdown: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.liveActivitySetting) private var setting
    let face: FocusTimerActivityState.Face
    var showsHours = true

    var body: some View {
        Group {
            switch face {
            case .running(let span):
                // The system's countdown takes all the width it can get, so the widest time sets the limit.
                Text(widestTime(in: span))
                    .hidden()
                    .overlay(alignment: .trailing) {
                        Text(
                            timerInterval: span,
                            pauseTime: setting.frozenTime,
                            countsDown: true,
                            showsHours: showsHours
                        )
                        .multilineTextAlignment(.trailing)
                    }
            case .paused(let seconds, _):
                Text(FocusTimerFormat.clock(TimeInterval(seconds)))
                    .foregroundStyle(theme.secondaryInk)
            case .timeIsUp, .done:
                EmptyView()
            }
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    private func widestTime(in span: ClosedRange<Date>) -> String {
        showsHours && span.upperBound.timeIntervalSince(span.lowerBound) >= 3600 ? "0:00:00" : "00:00"
    }
}
#endif
