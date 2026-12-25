import SwiftUI
import WidgetKit

/// The day at a glance: what the list is, how much is left, and a ring that fills up along the way.
struct WidgetHeader: View {
    @Environment(\.adhousedTheme) private var theme
    let list: WidgetChoreList

    var body: some View {
        Link(destination: AppRoute.today.url) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(list.heading)
                        .themeFont(.sectionTitle, in: theme)
                        .foregroundStyle(theme.primaryInk)
                    Text(list.summary)
                        .themeFont(.caption, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                        .contentTransition(.numericText(value: Double(list.leftCount)))
                        .invalidatableContent()
                }
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity, alignment: .leading)

                if let progress = list.progress {
                    WidgetDayRing(progress: progress, size: 36)
                        .invalidatableContent()
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityLabel("\(list.heading), \(list.spokenSummary)")
    }
}

/// How much of the day is done. Closes around a check mark at the end.
struct WidgetDayRing: View {
    @Environment(\.adhousedTheme) private var theme
    let progress: Double
    let size: CGFloat

    var body: some View {
        ZStack {
            ProgressRing(
                fraction: progress,
                color: theme.freshColor,
                track: theme.freshColor.opacity(0.2),
                lineWidth: size * 0.13
            )
            if progress >= 1 {
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.4, weight: .bold))
                    .foregroundStyle(theme.freshInk)
            }
        }
        .frame(width: size, height: size)
        .widgetAccentable()
        .accessibilityHidden(true)
    }
}
