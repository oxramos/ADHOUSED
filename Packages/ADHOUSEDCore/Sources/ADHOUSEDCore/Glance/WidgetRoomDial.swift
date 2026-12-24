import SwiftUI
import WidgetKit

/// A room's symbol in its own color, inside a ring that shows how fresh the room is.
struct WidgetRoomDial: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.widgetSurface) private var surface
    let room: WidgetRoom
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(theme.roomAccent(for: room.room).opacity(theme.isDark ? 0.2 : 0.15))
            ProgressRing(
                fraction: max(0.03, room.freshness),
                color: theme.color(for: room.stage),
                lineWidth: max(3, size * 0.08)
            )
            ChoreGlyph(
                iconSymbol: room.room.symbolName,
                color: surface.isMonochrome ? theme.primaryInk : theme.roomInk(for: room.room),
                size: size * 0.44
            )
        }
        .frame(width: size, height: size)
        .widgetAccentable()
        .accessibilityHidden(true)
    }
}
