import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// MARK: - Hex Color & WCAG Contrast Extensions

public extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch cleaned.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 78, 159, 110)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: Double(a) / 255.0
        )
    }

    func toHexString() -> String {
        #if canImport(UIKit)
        let uiColor = UIColor(self)
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        if uiColor.getRed(&r, green: &g, blue: &b, alpha: &a) {
            return String(
                format: "#%02X%02X%02X",
                Int(round(max(0, min(1, r)) * 255)),
                Int(round(max(0, min(1, g)) * 255)),
                Int(round(max(0, min(1, b)) * 255))
            )
        }
        #elseif canImport(AppKit)
        if let srgb = NSColor(self).usingColorSpace(.sRGB) {
            return String(
                format: "#%02X%02X%02X",
                Int(round(max(0, min(1, srgb.redComponent)) * 255)),
                Int(round(max(0, min(1, srgb.greenComponent)) * 255)),
                Int(round(max(0, min(1, srgb.blueComponent)) * 255))
            )
        }
        #endif
        return "#5E8C71"
    }

    static func relativeLuminance(ofHex hex: String) -> Double {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        func linear(_ c: Double) -> Double {
            c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    static func relativeLuminance(of color: Color) -> Double {
        relativeLuminance(ofHex: color.toHexString())
    }

    static func contrastRatio(between first: Color, and second: Color) -> Double {
        let l1 = relativeLuminance(of: first)
        let l2 = relativeLuminance(of: second)
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }

    /// True WCAG relative-luminance crossover (`0.189`) between `#0E0F13` dark ink and `#FFFFFF`,
    /// guaranteeing >= 4.37:1 contrast on any filled button, pill, or status badge.
    static func idealForeground(onHex hex: String) -> Color {
        relativeLuminance(ofHex: hex) > 0.189 ? Color(hex: "#0E0F13") : .white
    }

    static func idealForeground(on color: Color) -> Color {
        idealForeground(onHex: color.toHexString())
    }
}

// MARK: - Multi-Family Theme Token Palette + User Color Customization

public struct ADHOUSEDThemeTokens: Sendable {
    public var preset: ThemePreset
    public var isDark: Bool

    public var canvasBackground: Color
    public var canvasSecondary: Color
    public var cardSurface: Color
    public var cardElevatedSurface: Color
    public var primaryInk: Color
    public var secondaryInk: Color
    public var borderInk: Color
    public var hardShadowColor: Color

    public var accentPrimary: Color
    public var accentSecondary: Color
    public var onAccentPrimary: Color
    public var onAccentSecondary: Color

    public var freshColor: Color
    public var warmingColor: Color
    public var dueNowColor: Color
    public var urgentColor: Color

    public var onFresh: Color
    public var onWarming: Color
    public var onDueNow: Color
    public var onUrgent: Color

    public var cardCornerRadius: CGFloat
    public var pillCornerRadius: CGFloat
    public var cardBorderWidth: CGFloat
    public var usesHardOffsetShadow: Bool
    public var hardShadowOffset: CGFloat

    public var isTerminalHUD: Bool
    public var fontDesign: Font.Design
    public var focusGradientColors: [Color]

    // MARK: Scheme Helpers

    public static func effectiveColorScheme(
        preset: ThemePreset,
        preference: ColorSchemePreference,
        systemColorScheme: ColorScheme
    ) -> ColorScheme {
        switch preference {
        case .signature:
            if let sigDark = preset.signatureIsDark {
                return sigDark ? .dark : .light
            }
            return systemColorScheme
        case .system:
            return systemColorScheme
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }

    public static func preferredColorSchemeOverride(
        preset: ThemePreset,
        preference: ColorSchemePreference
    ) -> ColorScheme? {
        switch preference {
        case .signature:
            guard let sigDark = preset.signatureIsDark else { return nil }
            return sigDark ? .dark : .light
        case .system:
            return nil
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }

    public func hudTag(_ label: String) -> String {
        isTerminalHUD ? "[ \(label.uppercased()) ]" : label
    }

    // MARK: Token Resolution (Base Preset + Per-Theme User Color Overrides)

    public static func resolve(
        preset: ThemePreset,
        colorScheme: ColorScheme,
        overrides: ThemeColorOverrides? = nil
    ) -> ADHOUSEDThemeTokens {
        let effectiveOverrides = overrides ?? ADHOUSEDPreferences.shared.colorOverrides(for: preset)
        var tokens = resolveBase(preset: preset, isDark: colorScheme == .dark)
        tokens.apply(overrides: effectiveOverrides)
        return tokens
    }

    public mutating func apply(overrides: ThemeColorOverrides) {
        if let hex = overrides.canvasBackgroundHex {
            let customBg = Color(hex: hex)
            canvasBackground = customBg
            isDark = Color.relativeLuminance(ofHex: hex) < 0.35
            canvasSecondary = customBg.opacity(0.88)
        }
        if let hex = overrides.cardSurfaceHex {
            let customCard = Color(hex: hex)
            cardSurface = customCard
            cardElevatedSurface = customCard
        }
        if let hex = overrides.primaryInkHex {
            let customInk = Color(hex: hex)
            primaryInk = customInk
            secondaryInk = customInk.opacity(0.74)
        }
        if let hex = overrides.accentPrimaryHex {
            let customAccent = Color(hex: hex)
            accentPrimary = customAccent
            onAccentPrimary = Color.idealForeground(onHex: hex)
            focusGradientColors = [customAccent, accentSecondary]
        }
        if let hex = overrides.accentSecondaryHex {
            let customSec = Color(hex: hex)
            accentSecondary = customSec
            onAccentSecondary = Color.idealForeground(onHex: hex)
            focusGradientColors = [accentPrimary, customSec]
        }
        if let hex = overrides.freshColorHex {
            freshColor = Color(hex: hex)
            onFresh = Color.idealForeground(onHex: hex)
        }
        if let hex = overrides.dueNowColorHex {
            let customDue = Color(hex: hex)
            dueNowColor = customDue
            urgentColor = customDue
            onDueNow = Color.idealForeground(onHex: hex)
            onUrgent = Color.idealForeground(onHex: hex)
        }

        switch overrides.cornerStyle {
        case .themeDefault:
            break
        case .sharpTerminal:
            cardCornerRadius = 7
            pillCornerRadius = 5
        case .crispModern:
            cardCornerRadius = 14
            pillCornerRadius = 10
        case .softRounded:
            cardCornerRadius = 24
            pillCornerRadius = 99
        }

        switch overrides.fontStyle {
        case .themeDefault:
            break
        case .cleanSans:
            fontDesign = .default
        case .softRounded:
            fontDesign = .rounded
        case .monospaced:
            fontDesign = .monospaced
        }
    }

    private static func makeTokens(
        preset: ThemePreset,
        isDark: Bool,
        bg: String,
        bgSec: String,
        card: String,
        cardElev: String,
        ink: String,
        inkSec: String,
        border: String,
        accent1: String,
        accent2: String,
        fresh: String,
        warm: String,
        due: String,
        urgent: String,
        cardRadius: CGFloat,
        pillRadius: CGFloat,
        borderWidth: CGFloat = 1.0,
        hardShadow: Bool = false,
        terminalHUD: Bool = false,
        font: Font.Design = .default,
        focusGrad: [String]? = nil
    ) -> ADHOUSEDThemeTokens {
        let gradHexes = focusGrad ?? [accent1, accent2]
        return ADHOUSEDThemeTokens(
            preset: preset,
            isDark: isDark,
            canvasBackground: Color(hex: bg),
            canvasSecondary: Color(hex: bgSec),
            cardSurface: Color(hex: card),
            cardElevatedSurface: Color(hex: cardElev),
            primaryInk: Color(hex: ink),
            secondaryInk: Color(hex: inkSec),
            borderInk: Color(hex: border),
            hardShadowColor: hardShadow
                ? Color(hex: border)
                : Color.black.opacity(isDark ? 0.32 : 0.05),
            accentPrimary: Color(hex: accent1),
            accentSecondary: Color(hex: accent2),
            onAccentPrimary: Color.idealForeground(onHex: accent1),
            onAccentSecondary: Color.idealForeground(onHex: accent2),
            freshColor: Color(hex: fresh),
            warmingColor: Color(hex: warm),
            dueNowColor: Color(hex: due),
            urgentColor: Color(hex: urgent),
            onFresh: Color.idealForeground(onHex: fresh),
            onWarming: Color.idealForeground(onHex: warm),
            onDueNow: Color.idealForeground(onHex: due),
            onUrgent: Color.idealForeground(onHex: urgent),
            cardCornerRadius: cardRadius,
            pillCornerRadius: pillRadius,
            cardBorderWidth: borderWidth,
            usesHardOffsetShadow: hardShadow,
            hardShadowOffset: hardShadow ? 3.5 : 0,
            isTerminalHUD: terminalHUD,
            fontDesign: font,
            focusGradientColors: gradHexes.map { Color(hex: $0) }
        )
    }

    // swiftlint:disable function_body_length
    public static func resolveBase(preset: ThemePreset, isDark: Bool) -> ADHOUSEDThemeTokens {
        switch (preset, isDark) {

        // =================================================================
        // FAMILY 1: QUIET & MINIMAL · LOW STIMULATION
        // =================================================================

        // 1. Quiet Sanctuary (Warm Linen Light / Velvet Charcoal Dark)
        case (.quietSanctuary, false):
            return makeTokens(
                preset: preset, isDark: false,
                bg: "#F4F1EA", bgSec: "#E8E3D8", card: "#FCFBF8", cardElev: "#FFFFFF",
                ink: "#242320", inkSec: "#66625A", border: "#DFD9CC",
                accent1: "#4C755D", accent2: "#7A7062",
                fresh: "#4C755D", warm: "#A37235", due: "#B05D47", urgent: "#9E463A",
                cardRadius: 20, pillRadius: 12, borderWidth: 1.0, font: .rounded
            )
        case (.quietSanctuary, true):
            return makeTokens(
                preset: preset, isDark: true,
                bg: "#141517", bgSec: "#212327", card: "#1C1E22", cardElev: "#25282D",
                ink: "#EAE8E3", inkSec: "#9E9B93", border: "#30333B",
                accent1: "#82B095", accent2: "#ADA290",
                fresh: "#82B095", warm: "#D6AE72", due: "#D48972", urgent: "#CC6E60",
                cardRadius: 20, pillRadius: 12, borderWidth: 1.0, font: .rounded
            )

        // 2. Japandi Stone & Moss
        case (.japandiMoss, false):
            return makeTokens(
                preset: preset, isDark: false,
                bg: "#ECE8DF", bgSec: "#E0D9CD", card: "#F8F6F1", cardElev: "#FCFBF8",
                ink: "#22201C", inkSec: "#635D53", border: "#D3CBBF",
                accent1: "#46664E", accent2: "#85654B",
                fresh: "#46664E", warm: "#9E6E2B", due: "#AA573E", urgent: "#993F35",
                cardRadius: 16, pillRadius: 10, borderWidth: 1.0, font: .default
            )
        case (.japandiMoss, true):
            return makeTokens(
                preset: preset, isDark: true,
                bg: "#151614", bgSec: "#222420", card: "#1D1F1B", cardElev: "#272A24",
                ink: "#EAE6DC", inkSec: "#A29D91", border: "#33362F",
                accent1: "#86AD8C", accent2: "#BC997A",
                fresh: "#86AD8C", warm: "#D4A968", due: "#D48066", urgent: "#C96559",
                cardRadius: 16, pillRadius: 10, borderWidth: 1.0, font: .default
            )

        // 3. Nordic Daylight
        case (.nordicDaylight, false):
            return makeTokens(
                preset: preset, isDark: false,
                bg: "#EFF3F7", bgSec: "#E2E8F0", card: "#FFFFFF", cardElev: "#F8FAFC",
                ink: "#19222E", inkSec: "#586778", border: "#D4DEE8",
                accent1: "#3D668E", accent2: "#3E806E",
                fresh: "#3E806E", warm: "#A67322", due: "#B85642", urgent: "#AA3C3C",
                cardRadius: 18, pillRadius: 12, borderWidth: 1.0, font: .default
            )
        case (.nordicDaylight, true):
            return makeTokens(
                preset: preset, isDark: true,
                bg: "#11161D", bgSec: "#1C242F", card: "#182029", cardElev: "#222B37",
                ink: "#EAF0F7", inkSec: "#96A5B8", border: "#2B3646",
                accent1: "#7AAAD6", accent2: "#72BDA8",
                fresh: "#72BDA8", warm: "#E2B466", due: "#E3856E", urgent: "#DA6969",
                cardRadius: 18, pillRadius: 12, borderWidth: 1.0, font: .default
            )

        // =================================================================
        // FAMILY 2: MODERN ADHD FOCUS · CALM & COZY
        // =================================================================

        // 4. Matcha & Oat
        case (.matchaOat, false):
            return makeTokens(
                preset: preset, isDark: false,
                bg: "#F4F1E8", bgSec: "#E8E3D3", card: "#FFFDF9", cardElev: "#FFFFFF",
                ink: "#20271D", inkSec: "#5E6859", border: "#D8DDD0",
                accent1: "#497E44", accent2: "#BA5E4A",
                fresh: "#497E44", warm: "#A6731E", due: "#C2553E", urgent: "#B53E3E",
                cardRadius: 22, pillRadius: 14, borderWidth: 1.0, font: .rounded
            )
        case (.matchaOat, true):
            return makeTokens(
                preset: preset, isDark: true,
                bg: "#121712", bgSec: "#1E261E", card: "#192019", cardElev: "#232C23",
                ink: "#EEF4EA", inkSec: "#9EAE99", border: "#2E392E",
                accent1: "#88C681", accent2: "#EE9A87",
                fresh: "#88C681", warm: "#EBB95C", due: "#EE866E", urgent: "#E36767",
                cardRadius: 22, pillRadius: 14, borderWidth: 1.0, font: .rounded
            )

        // 5. Cozy Lo-Fi Dusk
        case (.lofiDusk, true):
            return makeTokens(
                preset: preset, isDark: true,
                bg: "#161420", bgSec: "#252134", card: "#201D2E", cardElev: "#2A263C",
                ink: "#F1EDF9", inkSec: "#A8A1C4", border: "#37324E",
                accent1: "#AA92F7", accent2: "#F4A182",
                fresh: "#7ACCA9", warm: "#F2C374", due: "#F48F81", urgent: "#EE6E82",
                cardRadius: 22, pillRadius: 14, borderWidth: 1.0, font: .rounded,
                focusGrad: ["#AA92F7", "#F4A182"]
            )
        case (.lofiDusk, false):
            return makeTokens(
                preset: preset, isDark: false,
                bg: "#F2EFF9", bgSec: "#E5DEF2", card: "#FFFFFF", cardElev: "#FCFAFF",
                ink: "#221C36", inkSec: "#635980", border: "#D6CCEC",
                accent1: "#684AD1", accent2: "#C45D3E",
                fresh: "#368566", warm: "#A66E1C", due: "#C44E3F", urgent: "#B5354B",
                cardRadius: 22, pillRadius: 14, borderWidth: 1.0, font: .rounded,
                focusGrad: ["#684AD1", "#C45D3E"]
            )

        // 6. Oceanic Deep Teal
        case (.oceanicFocus, true):
            return makeTokens(
                preset: preset, isDark: true,
                bg: "#0D171D", bgSec: "#172731", card: "#132129", cardElev: "#1B2E39",
                ink: "#E8F6F9", inkSec: "#93B4BE", border: "#253C48",
                accent1: "#42BEB6", accent2: "#69A8EC",
                fresh: "#52CE9D", warm: "#ECC76E", due: "#F2836B", urgent: "#EA7355",
                cardRadius: 20, pillRadius: 13, borderWidth: 1.0, font: .default,
                focusGrad: ["#42BEB6", "#69A8EC"]
            )
        case (.oceanicFocus, false):
            return makeTokens(
                preset: preset, isDark: false,
                bg: "#EBF3F5", bgSec: "#DAE8ED", card: "#FFFFFF", cardElev: "#F7FBFC",
                ink: "#10242C", inkSec: "#4C6A76", border: "#C7DCE2",
                accent1: "#197A76", accent2: "#2966A6",
                fresh: "#207E5B", warm: "#A37018", due: "#C24E36", urgent: "#B33830",
                cardRadius: 20, pillRadius: 13, borderWidth: 1.0, font: .default,
                focusGrad: ["#197A76", "#2966A6"]
            )

        // 7. Warm Linen Bento
        case (.warmTactileBento, false):
            return makeTokens(
                preset: preset, isDark: false,
                bg: "#F6F0E6", bgSec: "#ECE3D6", card: "#FFFFFF", cardElev: "#FBF8F3",
                ink: "#1E1915", inkSec: "#665C54", border: "#E2D9CC",
                accent1: "#33855B", accent2: "#BF6328",
                fresh: "#33855B", warm: "#A86C18", due: "#C44D32", urgent: "#B53333",
                cardRadius: 22, pillRadius: 14, borderWidth: 1.0
            )
        case (.warmTactileBento, true):
            return makeTokens(
                preset: preset, isDark: true,
                bg: "#0E0C0B", bgSec: "#1B1715", card: "#181512", cardElev: "#221E1A",
                ink: "#F6EFE7", inkSec: "#AA9F94", border: "#322B25",
                accent1: "#56C88C", accent2: "#F29E4C",
                fresh: "#56C88C", warm: "#F7B242", due: "#F26E51", urgent: "#F45656",
                cardRadius: 22, pillRadius: 14, borderWidth: 1.0
            )

        // 8. Tactile Studio Pop (Refined Neo-Brutalist)
        case (.chunkyNeoBrutalistPop, false):
            return makeTokens(
                preset: preset, isDark: false,
                bg: "#FAF7F0", bgSec: "#ECE8DD", card: "#FFFFFF", cardElev: "#FFFDF7",
                ink: "#121318", inkSec: "#4A4D5A", border: "#121318",
                accent1: "#1D58D8", accent2: "#0D8A60",
                fresh: "#0D8A60", warm: "#B46909", due: "#C9510C", urgent: "#C92A2A",
                cardRadius: 15, pillRadius: 10, borderWidth: 2.0, hardShadow: true,
                focusGrad: ["#121318", "#121318"]
            )
        case (.chunkyNeoBrutalistPop, true):
            return makeTokens(
                preset: preset, isDark: true,
                bg: "#101218", bgSec: "#1B1E28", card: "#181B24", cardElev: "#222633",
                ink: "#F6F7FB", inkSec: "#A8AEBF", border: "#E2E6F0",
                accent1: "#64A8FC", accent2: "#38D69D",
                fresh: "#38D69D", warm: "#FCC228", due: "#FC9640", urgent: "#FA7575",
                cardRadius: 15, pillRadius: 10, borderWidth: 1.8, hardShadow: true,
                focusGrad: ["#E2E6F0", "#E2E6F0"]
            )

        // =================================================================
        // FAMILY 3: OMARCHY · SIGNATURE HYPRLAND DESKTOPS
        // =================================================================

        // 9. Omarchy Tokyo Night (Quattro)
        case (.omarchyQuattro, true):
            return makeTokens(
                preset: preset, isDark: true,
                bg: "#14151E", bgSec: "#24283B", card: "#1C1E2B", cardElev: "#262A3E",
                ink: "#C8D1F8", inkSec: "#9CA7D1", border: "#3B4261",
                accent1: "#7AA2F7", accent2: "#BB9AF7",
                fresh: "#9ECE6A", warm: "#E0AF68", due: "#FF9E64", urgent: "#F7768E",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.2, terminalHUD: true, font: .monospaced,
                focusGrad: ["#7DCFFF", "#7AA2F7", "#BB9AF7"]
            )
        case (.omarchyQuattro, false):
            return makeTokens(
                preset: preset, isDark: false,
                bg: "#DFE1E8", bgSec: "#D2D4DD", card: "#F0F1F6", cardElev: "#F9F9FD",
                ink: "#2E344E", inkSec: "#505880", border: "#B5B9C9",
                accent1: "#256CD1", accent2: "#7040B5",
                fresh: "#4E6B31", warm: "#876637", due: "#AD5800", urgent: "#CC2355",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.2, terminalHUD: true, font: .monospaced,
                focusGrad: ["#007197", "#256CD1", "#7040B5"]
            )

        // 10. Omarchy Catppuccin (Mocha Dark / Latte Light)
        case (.omarchyCatppuccin, true):
            return makeTokens(
                preset: preset, isDark: true,
                bg: "#161622", bgSec: "#313244", card: "#1E1E2E", cardElev: "#28283D",
                ink: "#CDD6F4", inkSec: "#A8B0CC", border: "#45475A",
                accent1: "#CBA6F7", accent2: "#89B4FA",
                fresh: "#A6E3A1", warm: "#F9E2AF", due: "#FAB387", urgent: "#F38BA8",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.2, terminalHUD: true, font: .monospaced,
                focusGrad: ["#89DCEB", "#CBA6F7", "#F5C2E7"]
            )
        case (.omarchyCatppuccin, false):
            return makeTokens(
                preset: preset, isDark: false,
                bg: "#E4E7EE", bgSec: "#D8DCE6", card: "#F2F4F8", cardElev: "#FAFBFD",
                ink: "#3E4159", inkSec: "#5D6078", border: "#B8BCC8",
                accent1: "#792EE0", accent2: "#1B5CE0",
                fresh: "#358524", warm: "#A8680F", due: "#C74C06", urgent: "#BD0E34",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.2, terminalHUD: true, font: .monospaced,
                focusGrad: ["#1B5CE0", "#792EE0", "#D962B8"]
            )

        // 11. Omarchy Kanagawa (Wave Dark / Lotus Light)
        case (.omarchyKanagawa, true):
            return makeTokens(
                preset: preset, isDark: true,
                bg: "#15151C", bgSec: "#2A2A37", card: "#1F1F28", cardElev: "#2A2A37",
                ink: "#DCD7BA", inkSec: "#A8A89E", border: "#363646",
                accent1: "#7E9CD8", accent2: "#957FB8",
                fresh: "#98BB6C", warm: "#E6C384", due: "#FFA066", urgent: "#E46876",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.2, terminalHUD: true, font: .monospaced,
                focusGrad: ["#7FB4CA", "#7E9CD8", "#D27E99"]
            )
        case (.omarchyKanagawa, false):
            return makeTokens(
                preset: preset, isDark: false,
                bg: "#EFE8B6", bgSec: "#E3DAAC", card: "#FAF6DC", cardElev: "#FFFDF2",
                ink: "#37375C", inkSec: "#5E5E80", border: "#C4BC93",
                accent1: "#425C8A", accent2: "#5B457A",
                fresh: "#556E39", warm: "#9E5500", due: "#B86600", urgent: "#B33446",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.2, terminalHUD: true, font: .monospaced,
                focusGrad: ["#425C8A", "#5B457A", "#A64F6C"]
            )

        // 12. Omarchy Rosé Pine (Soho Pine Dark / Dawn Light)
        case (.omarchyRosePine, true):
            return makeTokens(
                preset: preset, isDark: true,
                bg: "#171522", bgSec: "#26233A", card: "#1F1D2E", cardElev: "#2A273F",
                ink: "#E0DEF4", inkSec: "#9A96B5", border: "#403D52",
                accent1: "#C4A7E7", accent2: "#EBBCBA",
                fresh: "#9CCFD8", warm: "#F6C177", due: "#EA9A97", urgent: "#EB6F92",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.2, terminalHUD: true, font: .monospaced,
                focusGrad: ["#9CCFD8", "#C4A7E7", "#EBBCBA"]
            )
        case (.omarchyRosePine, false):
            return makeTokens(
                preset: preset, isDark: false,
                bg: "#F6EFE6", bgSec: "#ECE2D8", card: "#FFFBF5", cardElev: "#FFFFFF",
                ink: "#4A4569", inkSec: "#696582", border: "#DBD5D4",
                accent1: "#7B6396", accent2: "#B85E5A",
                fresh: "#24637C", warm: "#AD6D18", due: "#B85854", urgent: "#A64B64",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.2, terminalHUD: true, font: .monospaced,
                focusGrad: ["#3E7C87", "#7B6396", "#B85E5A"]
            )

        // 13. Omarchy Nord Frost
        case (.omarchyNord, true):
            return makeTokens(
                preset: preset, isDark: true,
                bg: "#222731", bgSec: "#3B4252", card: "#2E3440", cardElev: "#3B4252",
                ink: "#ECEFF4", inkSec: "#D8DEE9", border: "#4C566A",
                accent1: "#88C0D0", accent2: "#81A1C1",
                fresh: "#A3BE8C", warm: "#EBCB8B", due: "#E09680", urgent: "#D07079",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.2, terminalHUD: true, font: .monospaced,
                focusGrad: ["#8FBCBB", "#88C0D0", "#81A1C1"]
            )
        case (.omarchyNord, false):
            return makeTokens(
                preset: preset, isDark: false,
                bg: "#E3E8F0", bgSec: "#D5DCE8", card: "#F0F3F8", cardElev: "#F9FBFE",
                ink: "#292E39", inkSec: "#495366", border: "#BFC7D6",
                accent1: "#4C709C", accent2: "#44688A",
                fresh: "#466E3A", warm: "#9C6E19", due: "#B05234", urgent: "#9E3540",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.2, terminalHUD: true, font: .monospaced,
                focusGrad: ["#4C709C", "#5E81AC"]
            )

        // 14. Omarchy Matte Black (Ghostty OLED)
        case (.omarchyMatteBlack, true):
            return makeTokens(
                preset: preset, isDark: true,
                bg: "#09090B", bgSec: "#1C1C21", card: "#141418", cardElev: "#1D1D23",
                ink: "#F4F4F5", inkSec: "#A5A5AE", border: "#2A2A30",
                accent1: "#34D399", accent2: "#38BDF8",
                fresh: "#34D399", warm: "#FBBF24", due: "#FB923C", urgent: "#F87171",
                cardRadius: 8, pillRadius: 6, borderWidth: 1.1, terminalHUD: true, font: .monospaced,
                focusGrad: ["#34D399", "#38BDF8"]
            )
        case (.omarchyMatteBlack, false):
            return makeTokens(
                preset: preset, isDark: false,
                bg: "#F2F2F4", bgSec: "#E4E4E7", card: "#FFFFFF", cardElev: "#FAFAFA",
                ink: "#09090B", inkSec: "#52525B", border: "#D4D4D8",
                accent1: "#18181B", accent2: "#047857",
                fresh: "#047857", warm: "#B45F04", due: "#C24A0A", urgent: "#B91C1C",
                cardRadius: 8, pillRadius: 6, borderWidth: 1.1, terminalHUD: true, font: .monospaced,
                focusGrad: ["#18181B", "#047857"]
            )

        // 15. Omarchy Everforest
        case (.omarchyEverforest, true):
            return makeTokens(
                preset: preset, isDark: true,
                bg: "#1D2225", bgSec: "#2E383C", card: "#272E33", cardElev: "#323C41",
                ink: "#D6C9AD", inkSec: "#A2AEA5", border: "#414B50",
                accent1: "#A7C080", accent2: "#83C092",
                fresh: "#A7C080", warm: "#DBBC7F", due: "#E69875", urgent: "#E67E80",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.2, terminalHUD: true, font: .monospaced,
                focusGrad: ["#A7C080", "#83C092", "#7FBBB3"]
            )
        case (.omarchyEverforest, false):
            return makeTokens(
                preset: preset, isDark: false,
                bg: "#EFE6CE", bgSec: "#E3DCC0", card: "#FCF6E4", cardElev: "#FFFBEF",
                ink: "#3F4B52", inkSec: "#5D6B60", border: "#CFC2A6",
                accent1: "#5A6E00", accent2: "#267A59",
                fresh: "#546900", warm: "#9E6E00", due: "#BD530E", urgent: "#C23634",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.2, terminalHUD: true, font: .monospaced,
                focusGrad: ["#5A6E00", "#267A59"]
            )

        // =================================================================
        // FAMILY 4: OMARCHY · RETRO, CYBER & TONAL
        // =================================================================

        // 16. Omarchy Gruvbox Material
        case (.omarchyGruvbox, true):
            return makeTokens(
                preset: preset, isDark: true,
                bg: "#1B1E1F", bgSec: "#32302F", card: "#262626", cardElev: "#32302F",
                ink: "#D8C39E", inkSec: "#ADA08B", border: "#45403D",
                accent1: "#D8A657", accent2: "#7DAEA3",
                fresh: "#A9B665", warm: "#D8A657", due: "#E78A4E", urgent: "#EA6962",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.2, terminalHUD: true, font: .monospaced,
                focusGrad: ["#A9B665", "#D8A657", "#E78A4E"]
            )
        case (.omarchyGruvbox, false):
            return makeTokens(
                preset: preset, isDark: false,
                bg: "#EFE1B6", bgSec: "#E3D3A8", card: "#FAF6D8", cardElev: "#FFFBEF",
                ink: "#363230", inkSec: "#5E544C", border: "#D1C09D",
                accent1: "#9C640E", accent2: "#3A6E4E",
                fresh: "#4E7D50", warm: "#9C640E", due: "#A63602", urgent: "#990005",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.2, terminalHUD: true, font: .monospaced,
                focusGrad: ["#4E7D50", "#9C640E", "#A63602"]
            )

        // 17. Omarchy Cyberpunk
        case (.omarchyCyberpunk, true):
            return makeTokens(
                preset: preset, isDark: true,
                bg: "#100F1A", bgSec: "#231E38", card: "#191628", cardElev: "#26203E",
                ink: "#F4ECFF", inkSec: "#B8A9DA", border: "#4E387E",
                accent1: "#3BF4FB", accent2: "#FF5EE2",
                fresh: "#00F5A0", warm: "#FFE64D", due: "#FF66E5", urgent: "#FF3B6B",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.3, terminalHUD: true, font: .monospaced,
                focusGrad: ["#3BF4FB", "#8B5CF6", "#FF5EE2"]
            )
        case (.omarchyCyberpunk, false):
            return makeTokens(
                preset: preset, isDark: false,
                bg: "#F0E9F8", bgSec: "#E2D5F1", card: "#FCF9FF", cardElev: "#FFFFFF",
                ink: "#1B0F2E", inkSec: "#5E4780", border: "#C2AAE3",
                accent1: "#C4148C", accent2: "#007A94",
                fresh: "#007D57", warm: "#A36E00", due: "#C4148C", urgent: "#CC1846",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.3, terminalHUD: true, font: .monospaced,
                focusGrad: ["#007A94", "#7C4DFF", "#C4148C"]
            )

        // 18. Omarchy Mono Slate (Quattro Minimal)
        case (.quattroMinimal, true):
            return makeTokens(
                preset: preset, isDark: true,
                bg: "#12131B", bgSec: "#232733", card: "#1A1D26", cardElev: "#262B38",
                ink: "#E8EDF3", inkSec: "#9AA5B6", border: "#384050",
                accent1: "#B4C7DC", accent2: "#8CA0B8",
                fresh: "#8EC2A8", warm: "#DEB878", due: "#E09A6C", urgent: "#DE7E7E",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.2, terminalHUD: true, font: .monospaced,
                focusGrad: ["#B4C7DC", "#8CA0B8"]
            )
        case (.quattroMinimal, false):
            return makeTokens(
                preset: preset, isDark: false,
                bg: "#DAE2EA", bgSec: "#C9D4DF", card: "#F0F4F8", cardElev: "#F8FAFC",
                ink: "#18202A", inkSec: "#4C5B6B", border: "#AABAC9",
                accent1: "#3D5063", accent2: "#54687E",
                fresh: "#366656", warm: "#876A2B", due: "#A85232", urgent: "#96363C",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.2, terminalHUD: true, font: .monospaced,
                focusGrad: ["#3D5063", "#54687E"]
            )

        // 19. Omarchy Mineral Ash
        case (.quattroAsh, true):
            return makeTokens(
                preset: preset, isDark: true,
                bg: "#141418", bgSec: "#27262D", card: "#1D1D23", cardElev: "#2B2A31",
                ink: "#ECE6DA", inkSec: "#A8A195", border: "#403E46",
                accent1: "#DBD1C0", accent2: "#B5A692",
                fresh: "#9EC28E", warm: "#E0BE78", due: "#E39868", urgent: "#DE7E70",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.2, terminalHUD: true, font: .monospaced,
                focusGrad: ["#E6DEC8", "#BEB3A0"]
            )
        case (.quattroAsh, false):
            return makeTokens(
                preset: preset, isDark: false,
                bg: "#E6DFCE", bgSec: "#D9CFBA", card: "#F6F1E6", cardElev: "#FCF9F2",
                ink: "#241E12", inkSec: "#5E513A", border: "#C6B697",
                accent1: "#665127", accent2: "#7E6635",
                fresh: "#4A6635", warm: "#996A12", due: "#9E4F18", urgent: "#A33327",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.2, terminalHUD: true, font: .monospaced,
                focusGrad: ["#7E6635", "#665127"]
            )

        // 20. Omarchy Amber Phosphor
        case (.omarchyAmber, true):
            return makeTokens(
                preset: preset, isDark: true,
                bg: "#11100E", bgSec: "#262118", card: "#1B1814", cardElev: "#29231B",
                ink: "#F7EEDB", inkSec: "#B8A586", border: "#4A3A21",
                accent1: "#E8AC3F", accent2: "#FA8C66",
                fresh: "#C5D457", warm: "#FAEE68", due: "#FAAE59", urgent: "#FE5E35",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.25, terminalHUD: true, font: .monospaced,
                focusGrad: ["#FAEE68", "#E8AC3F", "#FE6828"]
            )
        case (.omarchyAmber, false):
            return makeTokens(
                preset: preset, isDark: false,
                bg: "#F5ECD6", bgSec: "#E8DEC0", card: "#FFFDF7", cardElev: "#FFFFFF",
                ink: "#221803", inkSec: "#634C12", border: "#D8C492",
                accent1: "#9E6803", accent2: "#C44B0E",
                fresh: "#4C7319", warm: "#A36D00", due: "#C44B0E", urgent: "#B82418",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.25, terminalHUD: true, font: .monospaced,
                focusGrad: ["#D99B04", "#C44B0E"]
            )

        // 21. Omarchy Solar Copper
        case (.omarchySolarFlare, false):
            return makeTokens(
                preset: preset, isDark: false,
                bg: "#F6E4D1", bgSec: "#EBD2B9", card: "#FFF9F2", cardElev: "#FFFCF8",
                ink: "#261206", inkSec: "#663D22", border: "#DCB28C",
                accent1: "#BD4C1A", accent2: "#8F3D16",
                fresh: "#46751E", warm: "#A65E0C", due: "#C74414", urgent: "#B02020",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.25, terminalHUD: true, font: .monospaced,
                focusGrad: ["#E07B22", "#BD4C1A", "#8F3D16"]
            )
        case (.omarchySolarFlare, true):
            return makeTokens(
                preset: preset, isDark: true,
                bg: "#120E0C", bgSec: "#291E18", card: "#1E1612", cardElev: "#2B201A",
                ink: "#FFF0E3", inkSec: "#C49E82", border: "#543524",
                accent1: "#FA882E", accent2: "#FAEE68",
                fresh: "#B0D656", warm: "#FAEE68", due: "#FA7032", urgent: "#FE423D",
                cardRadius: 10, pillRadius: 7, borderWidth: 1.25, terminalHUD: true, font: .monospaced,
                focusGrad: ["#FAEE68", "#FA882E", "#FE423D"]
            )
        }
    }
    // swiftlint:enable function_body_length

    public func color(for stage: FreshnessStage) -> Color {
        switch stage {
        case .fresh: return freshColor
        case .warming: return warmingColor
        case .dueToday: return dueNowColor
        case .needsAttentionNow: return urgentColor
        }
    }

    public func onColor(for stage: FreshnessStage) -> Color {
        switch stage {
        case .fresh: return onFresh
        case .warming: return onWarming
        case .dueToday: return onDueNow
        case .needsAttentionNow: return onUrgent
        }
    }

    public func roomAccent(for room: RoomCategory) -> Color {
        if preset == .quattroMinimal || preset == .quattroAsh || preset == .quietSanctuary {
            switch room {
            case .kitchen, .living, .general: return accentPrimary
            case .bathroom, .laundry, .bedroom: return accentSecondary
            case .petsAndPlants: return freshColor
            case .entryAndTrash: return dueNowColor
            }
        }

        switch room {
        case .kitchen: return warmingColor
        case .bathroom: return accentSecondary
        case .bedroom: return isDark ? Color(hex: "#B497E7") : Color(hex: "#6B4BA8")
        case .living: return accentPrimary
        case .laundry: return isDark ? Color(hex: "#73A9E6") : Color(hex: "#3366A6")
        case .petsAndPlants: return freshColor
        case .entryAndTrash: return dueNowColor
        case .general: return accentPrimary
        }
    }

    public func onRoomAccent(for room: RoomCategory) -> Color {
        Color.idealForeground(on: roomAccent(for: room))
    }
}

// MARK: - SwiftUI Environment Key

private struct ADHOUSEDThemeKey: EnvironmentKey {
    static let defaultValue = ADHOUSEDThemeTokens.resolve(preset: .quietSanctuary, colorScheme: .light)
}

public extension EnvironmentValues {
    var adhousedTheme: ADHOUSEDThemeTokens {
        get { self[ADHOUSEDThemeKey.self] }
        set { self[ADHOUSEDThemeKey.self] = newValue }
    }
}

// MARK: - Dimensional Card, Input Field & Tactile Gradient Button Modifiers

public struct ThemedCardModifier: ViewModifier {
    @Environment(\.adhousedTheme) private var theme
    public var highlightTint: Color?
    public var leadingStripe: Color?
    public var compact: Bool

    public init(highlightTint: Color? = nil, leadingStripe: Color? = nil, compact: Bool = false) {
        self.highlightTint = highlightTint
        self.leadingStripe = leadingStripe
        self.compact = compact
    }

    public func body(content: Content) -> some View {
        let radius = compact
            ? max(theme.isTerminalHUD ? 7 : 12, theme.cardCornerRadius - (theme.isTerminalHUD ? 2 : 6))
            : theme.cardCornerRadius
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)

        content
            .background {
                ZStack {
                    if theme.usesHardOffsetShadow {
                        shape
                            .fill(highlightTint ?? theme.hardShadowColor)
                            .offset(
                                x: compact ? 2.5 : theme.hardShadowOffset,
                                y: compact ? 2.5 : theme.hardShadowOffset
                            )
                    }

                    // Base card surface + subtle top-lit elevation gradient
                    shape
                        .fill(theme.cardSurface)
                    shape
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(theme.isDark ? 0.045 : 0.55),
                                    Color.clear,
                                    Color.black.opacity(theme.isDark ? 0.14 : 0.015)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                    if let highlightTint, !theme.usesHardOffsetShadow {
                        shape
                            .fill(
                                LinearGradient(
                                    colors: [
                                        highlightTint.opacity(theme.isTerminalHUD ? (theme.isDark ? 0.09 : 0.055) : (theme.isDark ? 0.10 : 0.065)),
                                        highlightTint.opacity(0.012)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
                }
            }
            .overlay(alignment: .leading) {
                if let leadingStripe {
                    UnevenRoundedRectangle(
                        topLeadingRadius: radius,
                        bottomLeadingRadius: radius,
                        bottomTrailingRadius: 2,
                        topTrailingRadius: 2,
                        style: .continuous
                    )
                    .fill(leadingStripe)
                    .frame(width: 4.5)
                    .padding(.vertical, 1)
                }
            }
            .overlay {
                if theme.isTerminalHUD && highlightTint != nil {
                    shape
                        .strokeBorder(
                            LinearGradient(
                                colors: theme.focusGradientColors,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: compact ? 1.35 : 1.65
                        )
                } else if theme.usesHardOffsetShadow {
                    shape
                        .strokeBorder(theme.borderInk, lineWidth: theme.cardBorderWidth)
                } else {
                    ZStack {
                        shape
                            .strokeBorder(
                                highlightTint != nil
                                    ? (highlightTint ?? theme.borderInk).opacity(0.48)
                                    : theme.borderInk,
                                lineWidth: theme.cardBorderWidth
                            )
                        // Subtle top-lit specular rim
                        shape
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(theme.isDark ? 0.10 : 0.65),
                                        Color.clear
                                    ],
                                    startPoint: .top,
                                    endPoint: .center
                                ),
                                lineWidth: 0.8
                            )
                    }
                }
            }
            .shadow(
                color: theme.usesHardOffsetShadow
                    ? .clear
                    : (theme.isTerminalHUD
                        ? Color.black.opacity(theme.isDark ? 0.36 : 0.06)
                        : theme.hardShadowColor),
                radius: compact ? 5 : 10,
                x: 0,
                y: compact ? 2 : 4
            )
    }
}

public struct ThemedInputFieldModifier: ViewModifier {
    @Environment(\.adhousedTheme) private var theme

    public init() {}

    public func body(content: Content) -> some View {
        let radius: CGFloat = theme.isTerminalHUD ? 7 : 12
        content
            .foregroundStyle(theme.primaryInk)
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(theme.canvasSecondary)
            )
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(theme.borderInk.opacity(0.75), lineWidth: 0.9)
            }
    }
}

public extension View {
    func adhousedCard(highlightTint: Color? = nil, leadingStripe: Color? = nil, compact: Bool = false) -> some View {
        modifier(ThemedCardModifier(highlightTint: highlightTint, leadingStripe: leadingStripe, compact: compact))
    }

    func adhousedInputField() -> some View {
        modifier(ThemedInputFieldModifier())
    }

    func adhousedAnimation<V: Equatable>(_ animation: Animation?, value: V, reduceMotion: Bool) -> some View {
        self.animation(reduceMotion ? nil : animation, value: value)
    }
}

public struct TactileActionButtonStyle: ButtonStyle {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public var fill: Color
    public var foreground: Color
    public var cornerRadius: CGFloat?

    public init(fill: Color, foreground: Color = .white, cornerRadius: CGFloat? = nil) {
        self.fill = fill
        self.foreground = foreground
        self.cornerRadius = cornerRadius
    }

    public func makeBody(configuration: Configuration) -> some View {
        let radius = cornerRadius ?? theme.pillCornerRadius
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let pressed = configuration.isPressed

        configuration.label
            .foregroundStyle(foreground)
            .shadow(
                color: .black.opacity(foreground == .white ? 0.18 : 0.0),
                radius: 0.8,
                x: 0,
                y: 0.8
            )
            .background {
                ZStack {
                    if theme.usesHardOffsetShadow {
                        shape
                            .fill(theme.borderInk)
                            .offset(x: pressed ? 0.5 : 2.8, y: pressed ? 0.5 : 2.8)
                    }
                    shape.fill(fill.opacity(theme.isTerminalHUD && pressed ? 0.84 : 1.0))

                    // Burnished top-lit sheen (matches Omarchy Quattro 4.x Interactive States)
                    shape.fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(theme.isDark ? 0.16 : 0.22),
                                Color.clear,
                                Color.black.opacity(theme.isDark ? 0.16 : 0.06)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
            }
            .overlay {
                if theme.usesHardOffsetShadow {
                    shape.strokeBorder(theme.borderInk, lineWidth: 1.8)
                } else if theme.isTerminalHUD {
                    if pressed {
                        shape.strokeBorder(
                            LinearGradient(
                                colors: theme.focusGradientColors,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.6
                        )
                    } else {
                        ZStack {
                            shape.strokeBorder(theme.borderInk.opacity(0.75), lineWidth: 1.0)
                            shape.strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.28), Color.clear],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.9
                            )
                        }
                    }
                } else {
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(theme.isDark ? 0.18 : 0.45),
                                theme.borderInk.opacity(0.55)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.9
                    )
                }
            }
            .offset(
                x: theme.usesHardOffsetShadow && pressed ? 2.0 : 0,
                y: theme.usesHardOffsetShadow && pressed ? 2.0 : 0
            )
            .scaleEffect(!reduceMotion && !theme.usesHardOffsetShadow && pressed ? (theme.isTerminalHUD ? 0.975 : 0.96) : 1.0)
            .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.72), value: pressed)
    }
}
