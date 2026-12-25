import SwiftUI

/// A chore's name, crossed out for as long as "Done" can still be taken back.
struct WidgetChoreTitle: View {
    @Environment(\.adhousedTheme) private var theme
    let chore: WidgetChore
    var style = ThemeTextStyle.cardTitle
    var lineLimit = 1

    var body: some View {
        Text(SalientTextFormatter.format(chore.title, bionicEnabled: ADHOUSEDPreferences.shared.bionicReadingEnabled))
            .themeFont(style, in: theme)
            .strikethrough(isCrossedOut)
            .foregroundStyle(isCrossedOut ? theme.secondaryInk : theme.primaryInk)
            .multilineTextAlignment(.leading)
            .lineLimit(lineLimit)
    }

    private var isCrossedOut: Bool { chore.progress == .justDone }
}
