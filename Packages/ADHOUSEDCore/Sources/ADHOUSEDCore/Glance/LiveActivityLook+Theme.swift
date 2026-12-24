import SwiftUI

extension LiveActivityLook {
    private var preset: ThemePreset { ThemePreset(rawValue: presetRaw) ?? .quietSanctuary }

    /// - Parameter systemScheme: Decides unless the person chose a look that is always light or always dark.
    func theme(in systemScheme: ColorScheme) -> ADHOUSEDThemeTokens {
        let scheme = prefersDark.map { $0 ? ColorScheme.dark : .light } ?? systemScheme
        return .resolve(preset: preset, colorScheme: scheme, overrides: overrides)
    }

    /// The dark side of the theme for places that are black whatever someone chose, like the Dynamic Island.
    var themeOnBlack: ADHOUSEDThemeTokens {
        // Someone's own background, card and text colors only belong together with a canvas that isn't there.
        var overrides = overrides
        overrides.canvasBackgroundHex = nil
        overrides.cardSurfaceHex = nil
        overrides.primaryInkHex = nil
        // Their accent and freshness colors stay, as long as they can be seen.
        overrides.accentPrimaryHex = Self.legibleOnBlack(overrides.accentPrimaryHex)
        overrides.accentSecondaryHex = Self.legibleOnBlack(overrides.accentSecondaryHex)
        overrides.freshColorHex = Self.legibleOnBlack(overrides.freshColorHex)
        overrides.dueNowColorHex = Self.legibleOnBlack(overrides.dueNowColorHex)
        return .resolve(preset: preset, colorScheme: .dark, overrides: overrides)
    }

    /// For the line that sets the Dynamic Island apart from a dark screen.
    public var keylineTint: Color { themeOnBlack.accentPrimary }

    private static func legibleOnBlack(_ hex: String?) -> String? {
        hex.flatMap(HexColor.init)?.readable(on: [.black]).hexString
    }
}
