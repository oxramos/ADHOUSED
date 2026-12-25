import ADHOUSEDCore
import SwiftUI

/// A room's glyph in its own color, inside a ring that shows how fresh the room is.
struct RoomDial: View {
    let summary: RoomSummary
    var size: CGFloat = 56
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        let lineWidth = max(3, size * 0.08)
        ZStack {
            // The gap inside the ring keeps the two colors apart. In some themes they are close.
            Circle()
                .fill(theme.roomAccent(for: summary.room).opacity(theme.isDark ? 0.2 : 0.15))
                .padding(lineWidth * 1.5)
            ProgressRing(fraction: summary.freshness, color: theme.ink(for: summary.stage), lineWidth: lineWidth)
            ChoreGlyph(iconSymbol: summary.room.symbolName, color: theme.roomInk(for: summary.room), size: size * 0.42)
        }
        .frame(width: size, height: size)
        .animation(.snappy, value: summary.freshness)
        .accessibilityElement()
        .accessibilityLabel(HomeOutlook.spoken(freshness: summary.freshness))
    }
}
