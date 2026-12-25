import SwiftUI

/// The theme a widget was made with, kept with its content so that a new look always comes with a new timeline.
public struct WidgetLook: Equatable, Sendable {
    let preset: ThemePreset
    let overrides: ThemeColorOverrides
    /// `nil` follows the system.
    let fixedAppearanceIsDark: Bool?

    /// The look chosen in the app. Reads the settings anew instead of using the shared ones, because WidgetKit can ask
    /// for a placeholder on any thread.
    public static var current: WidgetLook {
        let preferences = ADHOUSEDPreferences()
        return WidgetLook(
            preset: preferences.themePreset,
            overrides: preferences.colorOverrides(for: preferences.themePreset),
            fixedAppearanceIsDark: preferences.fixedAppearanceIsDark
        )
    }

    /// The accent for controls. The system draws a control that is on in this color on a light button, and on black in
    /// the Dynamic Island after a press of the Action button, so it has to show on both.
    public var controlTint: Color {
        let theme = ADHOUSEDThemeTokens.resolve(preset: preset, colorScheme: .light, overrides: overrides)
        return Color(
            theme.accentPrimary.hexColor
                .readable(on: [.white], minimumContrast: 3)
                .readable(on: [.black], minimumContrast: 3)
        )
    }

    /// The theme for one place, adjusted to what the system leaves of its colors there.
    public func theme(on surface: WidgetSurface, systemScheme: ColorScheme) -> ADHOUSEDThemeTokens {
        switch surface {
        case .themed:
            let fixedScheme = fixedAppearanceIsDark.map { $0 ? ColorScheme.dark : .light }
            return .resolve(preset: preset, colorScheme: fixedScheme ?? systemScheme, overrides: overrides)
        case .distant:
            // Someone's own background and text colors only go together with the card, which isn't there.
            var overrides = overrides
            overrides.canvasBackgroundHex = nil
            overrides.cardSurfaceHex = nil
            overrides.primaryInkHex = nil
            return .resolve(preset: preset, colorScheme: systemScheme, overrides: overrides)
        case .tinted:
            return .resolve(preset: preset, colorScheme: .dark, overrides: overrides).tinted
        case .vibrant:
            return .resolve(preset: preset, colorScheme: .dark, overrides: overrides).vibrant
        }
    }
}

extension ADHOUSEDThemeTokens {
    /// For places that only keep the opacity of a color.
    var tinted: ADHOUSEDThemeTokens {
        inMonochrome(secondary: .white.opacity(0.7), faint: .white.opacity(0.25))
    }

    /// For places that only keep the brightness of a color. Solid grays stay clearer over a photo than sheer white.
    var vibrant: ADHOUSEDThemeTokens {
        inMonochrome(secondary: Color(white: 0.8), faint: Color(white: 0.4))
    }

    /// The same type and shapes in white, so that nothing depends on colors the system replaces.
    private func inMonochrome(secondary: Color, faint: Color) -> ADHOUSEDThemeTokens {
        var theme = self
        theme.isDark = true
        theme.primaryInk = .white
        theme.secondaryInk = secondary
        theme.borderInk = faint
        theme.accentPrimary = .white
        theme.accentInk = .white
        theme.freshColor = .white
        theme.warmingColor = .white
        theme.dueNowColor = .white
        theme.urgentColor = .white
        theme.freshInk = .white
        theme.warmingInk = .white
        theme.dueNowInk = .white
        theme.urgentInk = .white
        return theme
    }
}
