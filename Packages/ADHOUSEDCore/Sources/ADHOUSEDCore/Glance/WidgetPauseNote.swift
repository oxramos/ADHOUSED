import SwiftUI

/// Says when paused reminders start again.
struct WidgetPauseNote: View {
    @Environment(\.adhousedTheme) private var theme
    /// "at 6:00 PM" or "tomorrow".
    let remindersReturn: String
    var style = ThemeTextStyle.caption

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "bell.slash.fill")
                .imageScale(.small)
            Text("Back \(remindersReturn)")
                .lineLimit(1)
                .minimumScaleFactor(0.9)
        }
        .themeFont(style, in: theme)
        .foregroundStyle(theme.secondaryInk)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Reminders are back \(remindersReturn)")
    }
}
