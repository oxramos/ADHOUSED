import ADHOUSEDCore
import SwiftUI

/// Sits on the corner of a picture that changes when it's tapped.
struct EditMark: View {
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        Image(systemName: "pencil.circle.fill")
            .font(.system(size: 18))
            .symbolRenderingMode(.palette)
            .foregroundStyle(theme.onAccentPrimary, theme.accentPrimary)
            .accessibilityHidden(true)
    }
}
