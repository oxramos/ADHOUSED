import Foundation
import SwiftUI
import CoreText
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// MARK: - Bundled Font Registry (Omarchy Display + JetBrains Mono)

public enum ADHOUSEDFontRegistry {
    public static let omarchyDisplayPostScript = "OmarchyFont-Regular"
    public static let jetBrainsRegular = "JetBrainsMono-Regular"
    public static let jetBrainsMedium = "JetBrainsMono-Medium"
    public static let jetBrainsSemiBold = "JetBrainsMono-SemiBold"
    public static let jetBrainsBold = "JetBrainsMono-Bold"
    public static let jetBrainsExtraBold = "JetBrainsMono-ExtraBold"

    private static let lock = NSLock()
    private nonisolated(unsafe) static var didRegister = false
    private nonisolated(unsafe) static var availability: [String: Bool] = [:]

    private static let fontFileNames: [String] = [
        "OmarchyDisplay",
        "JetBrainsMono-Regular",
        "JetBrainsMono-Medium",
        "JetBrainsMono-SemiBold",
        "JetBrainsMono-Bold",
        "JetBrainsMono-ExtraBold"
    ]

    public static func registerFontsIfNeeded() {
        lock.lock()
        defer { lock.unlock() }
        guard !didRegister else { return }
        didRegister = true

        let candidateBundles: [Bundle] = [Bundle.module, Bundle.main]
        for fileName in fontFileNames {
            var registeredThisFont = false
            for bundle in candidateBundles where !registeredThisFont {
                let urls: [URL?] = [
                    bundle.url(forResource: fileName, withExtension: "ttf"),
                    bundle.url(forResource: fileName, withExtension: "ttf", subdirectory: "Fonts"),
                    bundle.url(forResource: fileName, withExtension: "ttf", subdirectory: "Resources/Fonts")
                ]
                for case let url? in urls {
                    CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
                    registeredThisFont = true
                    break
                }
            }
        }
    }

    /// Cached, because every piece of themed text asks.
    public static func isFontAvailable(_ postScriptName: String) -> Bool {
        registerFontsIfNeeded()
        lock.lock()
        defer { lock.unlock() }
        if let known = availability[postScriptName] { return known }
        #if canImport(UIKit)
        let isAvailable = UIFont(name: postScriptName, size: 14) != nil
        #elseif canImport(AppKit)
        let isAvailable = NSFont(name: postScriptName, size: 14) != nil
        #else
        let isAvailable = false
        #endif
        availability[postScriptName] = isAvailable
        return isAvailable
    }

    /// Sanitizes arbitrary strings into printable ASCII supported by `OmarchyFont-Regular`
    /// so smart quotes, accented letters, or dashes never render missing-glyph boxes.
    public static func sanitizeForOmarchyDisplay(_ raw: String) -> String {
        let normalized = raw
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "‘", with: "'")
            .replacingOccurrences(of: "“", with: "\"")
            .replacingOccurrences(of: "”", with: "\"")
            .replacingOccurrences(of: "—", with: "-")
            .replacingOccurrences(of: "–", with: "-")
            .replacingOccurrences(of: "·", with: "/")
            .replacingOccurrences(of: "•", with: "/")
            .folding(options: .diacriticInsensitive, locale: .current)

        let asciiScalars = normalized.unicodeScalars.filter { scalar in
            scalar.value >= 0x20 && scalar.value <= 0x7E
        }
        let cleaned = String(String.UnicodeScalarView(asciiScalars))
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")

        return cleaned.isEmpty ? "CHORES" : cleaned.uppercased()
    }
}

// MARK: - Type roles

/// Text roles shared by every theme. Sizes are matched so JetBrains Mono, rounded and plain system type
/// take up about the same width, and all of them follow Dynamic Type through the accessibility sizes.
public enum ThemeTextStyle: CaseIterable, Sendable {
    /// Screen titles.
    case heroDisplay
    /// The one chore in focus.
    case title
    case sectionTitle
    /// Row and card titles.
    case cardTitle
    case subheadlineStrong
    case bodyStrong
    case body
    /// Buttons and chips.
    case pillLabel
    case captionStrong
    case caption
    /// The smallest text in the app. Never use anything smaller.
    case microTag
    /// Large figures such as a count or a time left.
    case numeral

    public static let chip: ThemeTextStyle = .pillLabel
    public static let hudLabel: ThemeTextStyle = .microTag

    var relativeTextStyle: Font.TextStyle {
        switch self {
        case .heroDisplay, .numeral: .largeTitle
        case .title: .title2
        case .sectionTitle: .title3
        case .cardTitle: .headline
        case .bodyStrong, .body: .body
        case .subheadlineStrong, .pillLabel: .subheadline
        case .captionStrong, .caption: .footnote
        case .microTag: .caption
        }
    }

    var systemSize: CGFloat {
        switch self {
        case .numeral: 36
        case .heroDisplay: 31
        case .title: 24
        case .sectionTitle: 19
        case .cardTitle: 17
        case .bodyStrong, .body: 16
        case .subheadlineStrong: 15
        case .pillLabel: 14.5
        case .captionStrong, .caption: 13.5
        case .microTag: 12
        }
    }

    /// JetBrains Mono is about 15% wider than San Francisco, so it runs smaller at the same role.
    var monospacedSize: CGFloat {
        switch self {
        case .numeral: 32
        case .heroDisplay: 26
        case .title: 20.5
        case .sectionTitle: 17
        case .cardTitle: 15.5
        case .bodyStrong, .body: 14.5
        case .subheadlineStrong: 14
        case .pillLabel: 13.5
        case .captionStrong, .caption: 12.5
        case .microTag: 11.5
        }
    }

    static let omarchyDisplaySize: CGFloat = 24

    var systemWeight: Font.Weight {
        switch self {
        case .heroDisplay, .numeral, .title: .bold
        case .sectionTitle, .cardTitle, .subheadlineStrong, .bodyStrong, .pillLabel: .semibold
        case .captionStrong, .microTag: .medium
        case .body, .caption: .regular
        }
    }

    var jetBrainsName: String {
        switch self {
        case .heroDisplay, .numeral: ADHOUSEDFontRegistry.jetBrainsExtraBold
        case .title, .sectionTitle, .cardTitle: ADHOUSEDFontRegistry.jetBrainsBold
        case .subheadlineStrong, .bodyStrong, .pillLabel: ADHOUSEDFontRegistry.jetBrainsSemiBold
        case .captionStrong, .microTag: ADHOUSEDFontRegistry.jetBrainsMedium
        case .body, .caption: ADHOUSEDFontRegistry.jetBrainsRegular
        }
    }
}

/// How much each system text style grows at each Dynamic Type size, relative to the default "Large".
/// Taken from Apple's type specifications, so themed text keeps pace with the rest of iOS.
enum DynamicTypeScale {
    static func factor(for size: DynamicTypeSize, relativeTo style: Font.TextStyle) -> CGFloat {
        let sizes = pointSizes(for: style)
        let index = DynamicTypeSize.allCases.firstIndex(of: size) ?? defaultIndex
        return sizes[min(index, sizes.count - 1)] / sizes[defaultIndex]
    }

    private static let defaultIndex = 3

    /// Ordered xSmall, small, medium, large, xLarge, xxLarge, xxxLarge, accessibility1 ... accessibility5.
    private static func pointSizes(for style: Font.TextStyle) -> [CGFloat] {
        switch style {
        case .largeTitle: [31, 32, 33, 34, 36, 38, 40, 44, 48, 52, 56, 60]
        case .title: [25, 26, 27, 28, 30, 32, 34, 38, 43, 48, 53, 58]
        case .title2: [19, 20, 21, 22, 24, 26, 28, 34, 39, 44, 50, 56]
        case .title3: [17, 18, 19, 20, 22, 24, 26, 31, 37, 43, 49, 55]
        case .subheadline: [12, 13, 14, 15, 17, 19, 21, 25, 30, 36, 42, 49]
        case .footnote: [12, 12, 12, 13, 15, 17, 19, 23, 27, 33, 38, 44]
        case .caption: [11, 11, 11, 12, 14, 16, 18, 22, 26, 32, 37, 43]
        case .callout: [13, 14, 15, 16, 18, 20, 22, 26, 32, 38, 44, 51]
        default: [14, 15, 16, 17, 19, 21, 23, 28, 33, 40, 47, 53]
        }
    }
}

public extension ADHOUSEDThemeTokens {
    /// Whether hero titles should render in authentic Omarchy block-built display lettering.
    var usesOmarchyBlockLettering: Bool {
        let pref = ADHOUSEDPreferences.shared.displayLetteringStyle
        switch pref {
        case .omarchyBlock:
            return true
        case .dimensionalModern:
            return false
        case .autoTheme:
            return isTerminalHUD || preset.isOmarchyQuattroStyle
        }
    }

    private var usesJetBrainsMono: Bool {
        fontDesign == .monospaced && ADHOUSEDFontRegistry.isFontAvailable(ADHOUSEDFontRegistry.jetBrainsRegular)
    }

    private var hasOmarchyDisplayFont: Bool {
        ADHOUSEDFontRegistry.isFontAvailable(ADHOUSEDFontRegistry.omarchyDisplayPostScript)
    }

    /// Point size of a role at the default Dynamic Type size.
    func baseFontSize(for style: ThemeTextStyle) -> CGFloat {
        if style == .heroDisplay && usesOmarchyBlockLettering && hasOmarchyDisplayFont {
            return ThemeTextStyle.omarchyDisplaySize
        }
        return fontDesign == .monospaced ? style.monospacedSize : style.systemSize
    }

    static func dynamicScaleFactor(for size: DynamicTypeSize, style: ThemeTextStyle) -> CGFloat {
        DynamicTypeScale.factor(for: size, relativeTo: style.relativeTextStyle)
    }

    func font(_ style: ThemeTextStyle, dynamicTypeSize: DynamicTypeSize = .large) -> Font {
        ADHOUSEDFontRegistry.registerFontsIfNeeded()
        let size = baseFontSize(for: style) * Self.dynamicScaleFactor(for: dynamicTypeSize, style: style)

        if style == .heroDisplay && usesOmarchyBlockLettering && hasOmarchyDisplayFont {
            return .custom(ADHOUSEDFontRegistry.omarchyDisplayPostScript, fixedSize: size)
        }
        if usesJetBrainsMono {
            return .custom(style.jetBrainsName, fixedSize: size)
        }
        return .system(size: size, weight: style.systemWeight, design: fontDesign)
    }

    func tracking(for style: ThemeTextStyle) -> CGFloat {
        let isMono = fontDesign == .monospaced
        switch style {
        case .heroDisplay: return usesOmarchyBlockLettering ? 0.6 : (isMono ? -0.6 : -0.4)
        case .numeral, .title: return isMono ? -0.5 : -0.3
        case .sectionTitle, .cardTitle: return isMono ? -0.3 : -0.15
        case .subheadlineStrong, .bodyStrong, .body, .pillLabel: return isMono ? -0.2 : 0
        case .captionStrong, .caption, .microTag: return isMono ? -0.1 : 0
        }
    }

    /// Fill for Omarchy block lettering.
    var heroLetteringGradient: LinearGradient {
        LinearGradient(
            colors: [primaryInk, accentPrimary, isDark ? (focusGradientColors.last ?? accentSecondary) : accentSecondary],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

private struct ScaledThemeFontModifier: ViewModifier {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let style: ThemeTextStyle
    let theme: ADHOUSEDThemeTokens

    func body(content: Content) -> some View {
        content
            .font(theme.font(style, dynamicTypeSize: dynamicTypeSize))
            .tracking(theme.tracking(for: style))
    }
}

public extension View {
    func themeFont(_ style: ThemeTextStyle, in theme: ADHOUSEDThemeTokens) -> some View {
        modifier(ScaledThemeFontModifier(style: style, theme: theme))
    }
}

// MARK: - Signature Omarchy Geometric Prism Emblem (Circle · Split Chevron · Diamond)

public struct OmarchyPrismEmblemView: View {
    public let primary: Color
    public let secondary: Color
    public var height: CGFloat

    public init(primary: Color, secondary: Color, height: CGFloat = 14) {
        self.primary = primary
        self.secondary = secondary
        self.height = height
    }

    public var body: some View {
        let width = height * 2.55
        Canvas { context, size in
            let h = size.height
            let r = h * 0.44
            let cy = h * 0.50

            let topBandGrad = GraphicsContext.Shading.linearGradient(
                Gradient(colors: [
                    Color.white.opacity(0.45),
                    primary,
                    secondary
                ]),
                startPoint: CGPoint(x: 0, y: 0),
                endPoint: CGPoint(x: size.width, y: h * 0.55)
            )
            let bottomBandGrad = GraphicsContext.Shading.linearGradient(
                Gradient(colors: [
                    primary.opacity(0.88),
                    secondary.opacity(0.72)
                ]),
                startPoint: CGPoint(x: 0, y: h * 0.5),
                endPoint: CGPoint(x: size.width, y: h)
            )

            // 1. Faceted Circle (Left)
            let circleRect = CGRect(x: h * 0.06, y: cy - r, width: r * 2, height: r * 2)
            let circlePath = Path(ellipseIn: circleRect)
            context.drawLayer { layer in
                layer.clip(to: circlePath)
                layer.fill(Path(CGRect(x: circleRect.minX, y: 0, width: circleRect.width, height: cy)), with: topBandGrad)
                layer.fill(Path(CGRect(x: circleRect.minX, y: cy + 0.6, width: circleRect.width, height: cy)), with: bottomBandGrad)
            }

            // 2. Split Angled Chevron Wing (Center)
            let chevX = circleRect.maxX + h * 0.10
            let chevW = h * 0.72
            var topWing = Path()
            topWing.move(to: CGPoint(x: chevX, y: cy - r))
            topWing.addLine(to: CGPoint(x: chevX + chevW * 0.62, y: cy - r))
            topWing.addLine(to: CGPoint(x: chevX + chevW, y: cy - 0.5))
            topWing.addLine(to: CGPoint(x: chevX + chevW * 0.36, y: cy - 0.5))
            topWing.closeSubpath()
            context.fill(topWing, with: topBandGrad)

            var bottomWing = Path()
            bottomWing.move(to: CGPoint(x: chevX + chevW * 0.36, y: cy + 0.7))
            bottomWing.addLine(to: CGPoint(x: chevX + chevW, y: cy + 0.7))
            bottomWing.addLine(to: CGPoint(x: chevX + chevW * 0.62, y: cy + r))
            bottomWing.addLine(to: CGPoint(x: chevX, y: cy + r))
            bottomWing.closeSubpath()
            context.fill(bottomWing, with: bottomBandGrad)

            // 3. Faceted Diamond Prism (Right)
            let diaCenterX = chevX + chevW + h * 0.42
            var diamond = Path()
            diamond.move(to: CGPoint(x: diaCenterX, y: cy - r))
            diamond.addLine(to: CGPoint(x: diaCenterX + r * 0.92, y: cy))
            diamond.addLine(to: CGPoint(x: diaCenterX, y: cy + r))
            diamond.addLine(to: CGPoint(x: diaCenterX - r * 0.92, y: cy))
            diamond.closeSubpath()

            context.drawLayer { layer in
                layer.clip(to: diamond)
                layer.fill(Path(CGRect(x: diaCenterX - r, y: 0, width: r * 2, height: cy)), with: topBandGrad)
                layer.fill(Path(CGRect(x: diaCenterX - r, y: cy + 0.6, width: r * 2, height: cy)), with: bottomBandGrad)
            }
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
    }
}

// MARK: - Omarchy wordmark badge

public struct OmarchyWordmarkBadge: View {
    public let text: String
    public var fontSize: CGFloat
    public let gradientColors: [Color]
    public var isDark: Bool

    public init(
        text: String = "OMARCHY",
        fontSize: CGFloat = 11,
        gradientColors: [Color],
        isDark: Bool = true
    ) {
        self.text = text
        self.fontSize = fontSize
        self.gradientColors = gradientColors
        self.isDark = isDark
    }

    public var body: some View {
        let _ = ADHOUSEDFontRegistry.registerFontsIfNeeded()
        let sanitized = ADHOUSEDFontRegistry.sanitizeForOmarchyDisplay(text)
        let hasFont = ADHOUSEDFontRegistry.isFontAvailable(ADHOUSEDFontRegistry.omarchyDisplayPostScript)

        Text(sanitized)
            .font(
                hasFont
                    ? .custom(ADHOUSEDFontRegistry.omarchyDisplayPostScript, size: fontSize)
                    : .system(size: fontSize, weight: .black, design: .monospaced)
            )
            .tracking(0.5)
            .foregroundStyle(
                LinearGradient(
                    colors: gradientColors.isEmpty ? [.white] : gradientColors,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .shadow(color: .black.opacity(isDark ? 0.5 : 0.12), radius: 1, x: 0.8, y: 1.0)
            .fixedSize(horizontal: true, vertical: false)
    }
}
