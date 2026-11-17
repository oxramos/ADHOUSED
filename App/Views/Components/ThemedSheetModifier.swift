import SwiftUI
import ADHOUSEDCore

struct ThemedSheetModifier: ViewModifier {
    let theme: ADHOUSEDThemeTokens

    func body(content: Content) -> some View {
        content
            .fontDesign(theme.fontDesign)
            .environment(\.adhousedTheme, theme)
            .preferredColorScheme(theme.isDark ? .dark : .light)
    }
}

extension View {
    func themedSheet(_ theme: ADHOUSEDThemeTokens) -> some View {
        modifier(ThemedSheetModifier(theme: theme))
    }
}
