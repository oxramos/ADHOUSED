import SwiftUI

/// A room's name and how it's doing. Gets a little smaller, and then takes shorter words, before anything is cut off.
struct WidgetRoomText: View {
    @Environment(\.adhousedTheme) private var theme
    let room: WidgetRoom
    let nameStyle: ThemeTextStyle
    var alignment = HorizontalAlignment.leading

    var body: some View {
        VStack(alignment: alignment, spacing: 0) {
            ViewThatFits(in: .horizontal) {
                name(room.room.title, nameStyle)
                name(room.room.title, .captionStrong)
                name(room.room.title, .microTag)
                name(room.shortTitle, nameStyle, lineLimit: 2)
            }
            ViewThatFits(in: .horizontal) {
                status(room.status)
                status(room.shortStatus)
            }
        }
        .multilineTextAlignment(alignment == .center ? .center : .leading)
    }

    private func name(_ text: String, _ style: ThemeTextStyle, lineLimit: Int = 1) -> some View {
        Text(text)
            .themeFont(style, in: theme)
            .foregroundStyle(theme.primaryInk)
            .lineLimit(lineLimit)
    }

    private func status(_ text: String) -> some View {
        Text(text)
            .themeFont(.microTag, in: theme)
            .foregroundStyle(theme.secondaryInk)
            .lineLimit(1)
            .contentTransition(.numericText(value: Double(room.dueCount)))
    }
}
