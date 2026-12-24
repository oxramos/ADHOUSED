import SwiftUI
import WidgetKit

/// The home freshness widget: a ring for every room, at any size.
public struct WidgetHomeView: View {
    private let content: WidgetHomeContent
    private let layout: WidgetLayout

    public init(_ content: WidgetHomeContent, layout: WidgetLayout) {
        self.content = content
        self.layout = layout
    }

    public var body: some View {
        Group {
            switch content.state {
            case .rooms(let rooms, let freshness):
                if layout == .circular {
                    WidgetHomeGauge(freshness: freshness, dueCount: rooms.reduce(0) { $0 + $1.dueCount })
                } else if layout == .small, (2...3).contains(rooms.count) {
                    WidgetRoomList(rooms: rooms)
                } else if rooms.count == 1 || (layout != .small && rooms.count <= 4) {
                    WidgetRoomColumns(rooms: rooms)
                } else {
                    WidgetRoomGrid(rooms: rooms, isWide: layout != .small)
                }
            case .message(let message):
                if layout == .circular {
                    WidgetGaugeMessage(message: message)
                } else {
                    WidgetMessageView(message: message, layout: layout)
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .widgetURL(route.url)
    }

    private var route: AppRoute {
        switch content.state {
        case .rooms: .home
        case .message(let message): message.route
        }
    }
}

/// How fresh the whole home is, for the Lock Screen.
private struct WidgetHomeGauge: View {
    @Environment(\.adhousedTheme) private var theme
    let freshness: Double
    let dueCount: Int

    var body: some View {
        WidgetGauge(fraction: freshness) {
            ChoreGlyph(iconSymbol: "house.fill", color: theme.primaryInk, size: 26)
        }
        .accessibilityLabel("Home, \(WidgetRoom.spokenStatus(freshness: freshness, dueCount: dueCount))")
    }
}
