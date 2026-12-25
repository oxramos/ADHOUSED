import SwiftUI
import WidgetKit

/// The round Lock Screen widget: how many chores are left, inside a ring that fills up along the way.
struct WidgetCircularView: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.widgetSurface) private var surface
    let content: WidgetChoresContent

    var body: some View {
        switch content.state {
        case .chores(let list):
            WidgetGauge(fraction: list.progress ?? (list.leftCount > 0 ? 0 : 1)) {
                if list.leftCount > 0 { count(of: list) } else { checkMark }
            }
            .accessibilityLabel("\(list.heading), \(list.spokenSummary)")
        case .oneChore(let chore):
            WidgetGauge(fraction: chore.freshness) {
                ChoreGlyph(iconSymbol: chore.icon(on: surface), color: theme.primaryInk, size: 26)
            }
            .accessibilityLabel("\(chore.title), \(chore.due)")
        case .message(let message):
            WidgetGaugeMessage(message: message)
        }
    }

    private func count(of list: WidgetChoreList) -> some View {
        VStack(spacing: -3) {
            Text("\(list.leftCount)")
                .themeFont(.title, in: theme)
                .contentTransition(.numericText(value: Double(list.leftCount)))
                .invalidatableContent()
            Text(list.isDueToday ? "left" : "open")
                .themeFont(.microTag, in: theme)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    private var checkMark: some View {
        Image(systemName: "checkmark")
            .font(.system(size: 24, weight: .bold))
    }
}
