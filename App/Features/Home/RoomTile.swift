import ADHOUSEDCore
import SwiftUI

/// One room on the overview, in the room's own color.
struct RoomTile: View {
    let summary: RoomSummary
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RoomDial(summary: summary)
            Spacer(minLength: 18)
            VStack(alignment: .leading, spacing: 3) {
                Text(summary.room.title)
                    .themeFont(.cardTitle, in: theme)
                    .foregroundStyle(theme.primaryInk)
                Text(summary.status)
                    .themeFont(.captionStrong, in: theme)
                    .foregroundStyle(statusColor)
                    .contentTransition(.numericText(value: Double(summary.dueCount)))
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 148, maxHeight: .infinity, alignment: .topLeading)
        .background(alignment: .topTrailing) {
            // Stronger contrast is asked for by people who need a plain background.
            if contrast == .standard { backdrop }
        }
        .clipShape(theme.cardShape())
        // Just faint enough for the status to be easy to read in every theme.
        .adCard(.tinted(theme.roomAccent(for: summary.room).opacity(0.8)), padding: 0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(summary.room.title), \(summary.spokenStatus)")
    }

    private var statusColor: Color {
        if summary.dueCount > 0 { return theme.primaryInk }
        return summary.stage == .fresh ? theme.freshInk : theme.secondaryInk
    }

    /// The room's glyph again, large and faint, running off the one corner that never has text in it.
    private var backdrop: some View {
        ChoreGlyph(iconSymbol: summary.room.symbolName, color: theme.roomInk(for: summary.room), size: 96)
            .opacity(theme.isDark ? 0.16 : 0.11)
            .rotationEffect(.degrees(-10))
            .offset(x: 30, y: -28)
    }
}
