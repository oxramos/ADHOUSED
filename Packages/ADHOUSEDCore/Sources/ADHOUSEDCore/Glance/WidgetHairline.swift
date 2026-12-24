import SwiftUI

/// Separates what's up next from everything else.
struct WidgetHairline: View {
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        Rectangle()
            .fill(theme.hairline)
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}
