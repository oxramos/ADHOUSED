import ADHOUSEDCore
import SwiftUI

/// What the choices come down to: "Next due tomorrow, then every 3 days."
struct OutlookLine: View {
    let outlook: String
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            // The largest text needs the room more than the picture does.
            if !dynamicTypeSize.isAccessibilitySize {
                Image(systemName: "calendar")
                    .accessibilityHidden(true)
            }
            Text(outlook)
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(.opacity)
        }
        .themeFont(.subheadlineStrong, in: theme)
        .foregroundStyle(theme.primaryInk)
    }
}
