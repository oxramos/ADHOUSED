import SwiftUI
import WidgetKit

/// A ring along the edge of a round Lock Screen widget, with something in the middle.
struct WidgetGauge<Content: View>: View {
    @Environment(\.adhousedTheme) private var theme
    let fraction: Double
    @ViewBuilder let content: Content

    var body: some View {
        ZStack {
            ProgressRing(fraction: fraction, color: theme.primaryInk, track: theme.borderInk, lineWidth: 6)
                .widgetAccentable()
            content
                .foregroundStyle(theme.primaryInk)
                .padding(9)
        }
        .padding(1)
        .accessibilityElement(children: .ignore)
    }
}

/// A round widget with a single symbol: the day is done, or there is nothing to count.
struct WidgetGaugeMessage: View {
    @Environment(\.adhousedTheme) private var theme
    let message: WidgetMessage

    var body: some View {
        WidgetGauge(fraction: message.isDayDone ? 1 : 0) {
            ChoreGlyph(iconSymbol: message.symbol, color: theme.primaryInk, size: 26)
        }
        .accessibilityLabel(message.title)
    }
}
