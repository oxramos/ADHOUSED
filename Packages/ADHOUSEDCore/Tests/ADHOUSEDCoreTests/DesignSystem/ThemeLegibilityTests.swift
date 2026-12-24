import SwiftUI
import Testing
@testable import ADHOUSEDCore

@Suite("Every theme can be read")
struct ThemeLegibilityTests {
    /// Normal text needs 4.5 to 1. Rounding a color to one that a screen can show may cost a few hundredths of that.
    private static let clear = 4.5 - 0.05

    private func theme(_ preset: ThemePreset, _ appearance: ColorScheme) -> ADHOUSEDThemeTokens {
        ADHOUSEDThemeTokens.resolve(preset: preset, colorScheme: appearance, overrides: ThemeColorOverrides())
    }

    private func contrast(_ first: Color, _ second: Color) -> Double {
        first.hexColor.contrast(with: second.hexColor)
    }

    @Test("Text in every color is clear on cards and on the background", arguments: ThemePreset.allCases, [ColorScheme.light, .dark])
    func inks(preset: ThemePreset, appearance: ColorScheme) {
        let theme = theme(preset, appearance)
        let inks = [
            ("Text", theme.primaryInk),
            ("Quiet text", theme.secondaryInk),
            ("The accent", theme.accentInk),
            ("Fresh", theme.freshInk),
            ("Due soon", theme.warmingInk),
            ("Due", theme.dueNowInk),
            ("Waiting", theme.urgentInk)
        ] + RoomCategory.allCases.map { ($0.title, theme.roomInk(for: $0)) }
        let surfaces = [
            ("a card", theme.cardSurface),
            ("a raised card", theme.cardElevatedSurface),
            ("the background", theme.canvasBackground)
        ]
        for (name, ink) in inks {
            for (place, surface) in surfaces {
                #expect(contrast(ink, surface) >= Self.clear, "\(name) on \(place)")
            }
        }
    }

    @Test("Text on filled buttons and badges is clear", arguments: ThemePreset.allCases, [ColorScheme.light, .dark])
    func fills(preset: ThemePreset, appearance: ColorScheme) {
        let theme = theme(preset, appearance)
        let fills = [
            ("The accent", theme.onAccentPrimary, theme.accentPrimary),
            ("The second accent", theme.onAccentSecondary, theme.accentSecondary),
            ("Fresh", theme.onFresh, theme.freshColor),
            ("Due soon", theme.onWarming, theme.warmingColor),
            ("Due", theme.onDueNow, theme.dueNowColor),
            ("Waiting", theme.onUrgent, theme.urgentColor)
        ] + RoomCategory.allCases.map { ($0.title, theme.onRoomAccent(for: $0), theme.roomAccent(for: $0)) }
        for (name, text, fill) in fills {
            #expect(contrast(text, fill) >= 4.3, "\(name)")
        }
    }

    @Test("Colors someone picks stay clear as text too", arguments: [
        ThemeColorOverrides(accentPrimaryHex: "#FFF3B0", freshColorHex: "#E8FFE8", dueNowColorHex: "#FFE0E0"),
        ThemeColorOverrides(accentPrimaryHex: "#1A1A2E", freshColorHex: "#0B2B0B", dueNowColorHex: "#2B0000"),
        ThemeColorOverrides(canvasBackgroundHex: "#FFFFFF"),
        ThemeColorOverrides(canvasBackgroundHex: "#000000")
    ], [ColorScheme.light, .dark])
    func ownColors(overrides: ThemeColorOverrides, appearance: ColorScheme) {
        for preset in [ThemePreset.quietSanctuary, .lofiDusk, .omarchyGruvbox] {
            let theme = ADHOUSEDThemeTokens.resolve(preset: preset, colorScheme: appearance, overrides: overrides)
            for ink in [theme.primaryInk, theme.accentInk, theme.freshInk, theme.warmingInk, theme.dueNowInk, theme.urgentInk] {
                #expect(contrast(ink, theme.cardSurface) >= Self.clear)
                #expect(contrast(ink, theme.canvasBackground) >= Self.clear)
            }
        }
    }
}
