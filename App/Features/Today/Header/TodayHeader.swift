import ADHOUSEDCore
import SwiftUI

/// The state of the day in one glance: how much is left, how long that takes and how much is done.
struct TodayHeader: View {
    let summary: TodaySummary
    let date: Date
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            : AnyLayout(HStackLayout(spacing: 16))
        layout {
            VStack(alignment: .leading, spacing: 4) {
                Text(date, format: .dateTime.weekday(.wide).month(.wide).day())
                    .themeFont(.captionStrong, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                HeroTitle(summary.title)
                if let detail = summary.detail {
                    Text(detail)
                        .themeFont(.body, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .contentTransition(.numericText())
            .frame(maxWidth: .infinity, alignment: .leading)

            DayRing(progress: summary.progress, done: summary.done)
                // From here on it would take the room that the words need.
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .adhousedAnimation(.snappy, value: summary, reduceMotion: reduceMotion)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary.spoken)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Fills as chores get done, with their number inside.
private struct DayRing: View {
    let progress: Double
    let done: Int
    @ScaledMetric private var size: CGFloat = 72
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        ZStack {
            ProgressRing(fraction: progress, color: theme.freshColor, lineWidth: 7)
            if done == 0 && progress == 1 {
                // Nothing was due, so there is nothing to count.
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.3, weight: .semibold))
                    .foregroundStyle(theme.freshInk)
            } else {
                VStack(spacing: 0) {
                    Text(done, format: .number)
                        .themeFont(.title, in: theme)
                        .foregroundStyle(theme.primaryInk)
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(done)))
                    Text("done")
                        .themeFont(.microTag, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(10)
            }
        }
        .frame(width: size, height: size)
    }
}
