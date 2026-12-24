import SwiftUI

/// The card a widget sits on.
public struct WidgetBackground: View {
    @Environment(\.adhousedTheme) private var theme

    public init() {}

    public var body: some View {
        ZStack {
            theme.cardSurface
            LinearGradient(
                colors: [theme.accentPrimary.opacity(theme.isDark ? 0.1 : 0.07), theme.accentPrimary.opacity(0)],
                startPoint: .topLeading,
                endPoint: .center
            )
            if theme.isTerminalHUD {
                ContainerRelativeShape().strokeBorder(theme.focusGradient, lineWidth: 2)
            } else if theme.usesHardOffsetShadow {
                ContainerRelativeShape().strokeBorder(theme.borderInk, lineWidth: theme.cardBorderWidth)
            }
        }
    }
}
