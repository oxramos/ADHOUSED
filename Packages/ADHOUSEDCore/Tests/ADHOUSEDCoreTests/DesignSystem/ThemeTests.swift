import SwiftUI
import Testing
@testable import ADHOUSEDCore

@Suite("Themes")
struct ThemeTests {
    private func theme(
        _ preset: ThemePreset,
        _ appearance: ColorScheme,
        _ overrides: ThemeColorOverrides = ThemeColorOverrides()
    ) -> ADHOUSEDThemeTokens {
        ADHOUSEDThemeTokens.resolve(preset: preset, colorScheme: appearance, overrides: overrides)
    }

    @Test("There are 21, each with a light and a dark look")
    func everyTheme() {
        #expect(ThemePreset.allCases.count == 21)
        #expect(ThemeFamily.allCases.flatMap(\.presets) == ThemePreset.allCases)
        for preset in ThemePreset.allCases {
            let (light, dark) = (theme(preset, .light), theme(preset, .dark))
            #expect(!light.isDark && dark.isDark)
            #expect(light.canvasBackground.hexColor.luminance > dark.canvasBackground.hexColor.luminance)
            #expect(light.focusGradientColors.count >= 2 && dark.focusGradientColors.count >= 2)
        }
    }

    @Test("Only the Omarchy themes look like a terminal", arguments: ThemePreset.allCases)
    func terminals(preset: ThemePreset) {
        for theme in [theme(preset, .light), theme(preset, .dark)] {
            #expect(theme.isTerminalHUD == preset.isOmarchyQuattroStyle)
            #expect((theme.fontDesign == .monospaced) == preset.isOmarchyQuattroStyle)
            if preset.isOmarchyQuattroStyle { #expect((8...10).contains(theme.cardCornerRadius)) }
        }
        #expect(theme(preset, .dark).hudTag("Today") == (preset.isOmarchyQuattroStyle ? "[ TODAY ]" : "Today"))
    }

    @Test("Someone's own colors, corners and font replace the theme's, and the rest stays")
    func ownLook() {
        let own = ThemeColorOverrides(
            canvasBackgroundHex: "#101820",
            accentPrimaryHex: "#FFAA33",
            cornerStyle: .softRounded,
            fontStyle: .softRounded
        )
        let (theme, usual) = (theme(.omarchyQuattro, .dark, own), theme(.omarchyQuattro, .dark))
        #expect(theme.canvasBackground.hexColor.hexString == "#101820")
        #expect(theme.accentPrimary.hexColor.hexString == "#FFAA33")
        #expect(theme.cardCornerRadius == 24)
        #expect(theme.fontDesign == .rounded)
        #expect(theme.cardSurface == usual.cardSurface)
        #expect(theme.freshColor == usual.freshColor)
    }

    @Test("A light background turns a dark theme into a light one")
    func turnedAround() {
        let theme = theme(.lofiDusk, .dark, ThemeColorOverrides(canvasBackgroundHex: "#FFFDF5"))
        #expect(!theme.isDark)
        #expect(theme.primaryInk.hexColor.luminance < theme.cardSurface.hexColor.luminance)
    }

    @Test("Light or dark follows the theme, the iPhone or a choice", arguments: [
        (ThemePreset.omarchyCatppuccin, ColorSchemePreference.signature, ColorScheme.light, ColorScheme.dark),
        (.quietSanctuary, .signature, .dark, .light),
        (.quietSanctuary, .system, .dark, .dark),
        (.omarchyCatppuccin, .system, .light, .light),
        (.omarchyCatppuccin, .light, .dark, .light),
        (.quietSanctuary, .dark, .light, .dark)
    ])
    func appearance(preset: ThemePreset, preference: ColorSchemePreference, iPhone: ColorScheme, shown: ColorScheme) {
        #expect(
            ADHOUSEDThemeTokens.effectiveColorScheme(preset: preset, preference: preference, systemColorScheme: iPhone)
                == shown
        )
    }
}
