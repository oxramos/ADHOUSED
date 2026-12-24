import SwiftUI

/// A ring that empties or fills clockwise from the top.
public struct ProgressRing: View {
    @Environment(\.adhousedTheme) private var theme
    private let fraction: Double
    private let color: Color?
    private let track: Color?
    private let lineWidth: CGFloat

    public init(fraction: Double, color: Color? = nil, track: Color? = nil, lineWidth: CGFloat = 5) {
        self.fraction = min(1, max(0, fraction))
        self.color = color
        self.track = track
        self.lineWidth = lineWidth
    }

    public var body: some View {
        ZStack {
            Circle()
                .strokeBorder(track ?? theme.primaryInk.opacity(0.1), lineWidth: lineWidth)
            Circle()
                .inset(by: lineWidth / 2)
                .trim(from: 0, to: fraction)
                .stroke(color ?? theme.accentPrimary, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .accessibilityHidden(true)
    }
}

/// A chore's icon inside its freshness ring: full right after it's done, running down until it's due.
public struct FreshnessDial: View {
    @Environment(\.adhousedTheme) private var theme
    private let iconSymbol: String
    private let fill: Double
    private let stage: FreshnessStage
    private let size: CGFloat

    public init(iconSymbol: String, fill: Double, stage: FreshnessStage, size: CGFloat = 46) {
        self.iconSymbol = iconSymbol
        self.fill = fill
        self.stage = stage
        self.size = size
    }

    public init(iconSymbol: String, snapshot: TaskFreshnessSnapshot, size: CGFloat = 46) {
        self.init(iconSymbol: iconSymbol, fill: snapshot.batteryFill, stage: snapshot.stage, size: size)
    }

    public var body: some View {
        let color = theme.color(for: stage)
        let isDue = stage == .dueToday || stage == .needsAttentionNow
        ZStack {
            Circle().fill(color.opacity(theme.isDark ? 0.14 : 0.1))
            // Something due has an empty ring, so its track carries the color instead.
            ProgressRing(
                fraction: isDue ? 0 : max(0.05, fill),
                color: color,
                track: color.opacity(isDue ? 0.75 : 0.22),
                lineWidth: max(2, size * 0.065)
            )
            ChoreGlyph(iconSymbol: iconSymbol, color: theme.ink(for: stage), size: size * 0.46)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Just the icon, drawn as an Omarchy glyph, an SF Symbol or an emoji depending on the chore and theme.
public struct ChoreGlyph: View {
    @Environment(\.adhousedTheme) private var theme
    private let iconSymbol: String
    private let color: Color
    private let size: CGFloat
    private let styleOverride: IconStylePreference?

    public init(iconSymbol: String, color: Color, size: CGFloat = 22, styleOverride: IconStylePreference? = nil) {
        self.iconSymbol = iconSymbol
        self.color = color
        self.size = size
        self.styleOverride = styleOverride
    }

    public var body: some View {
        let style = IconStylePreference.current(in: theme, override: styleOverride)
        Group {
            if iconSymbol.hasPrefix("emoji:") {
                Text(String(iconSymbol.dropFirst("emoji:".count)))
                    .font(.system(size: size * 0.95))
            } else if let glyphKey = glyphKey(in: style) {
                StylizedVectorGlyphView(
                    glyphKey: glyphKey,
                    primaryColor: color,
                    secondaryColor: color.opacity(0.7),
                    glyphSize: size * 1.12
                )
            } else {
                Image(systemName: style == .minimalOutline ? outlinedSymbol : iconSymbol)
                    .symbolRenderingMode(style == .minimalOutline || style == .boldBadge ? .monochrome : .hierarchical)
                    .font(.system(size: size * 0.9, weight: weight(in: style)))
                    .foregroundStyle(color)
            }
        }
        .frame(width: size * 1.15, height: size * 1.15)
        .accessibilityHidden(true)
    }

    private func glyphKey(in style: IconStylePreference) -> String? {
        guard style == .omarchyPixelHUD || iconSymbol.hasPrefix("omarchy:") else { return nil }
        return ChoreIconCatalog.mappedOmarchyGlyphKey(for: iconSymbol)
    }

    /// Chores store the filled symbols. Each has an outline with the same name.
    private var outlinedSymbol: String {
        iconSymbol.hasSuffix(".fill") ? String(iconSymbol.dropLast(".fill".count)) : iconSymbol
    }

    private func weight(in style: IconStylePreference) -> Font.Weight {
        switch style {
        case .minimalOutline: .medium
        case .boldBadge: .bold
        case .autoTheme, .omarchyPixelHUD, .softMedallion: .semibold
        }
    }
}

/// Horizontal freshness meter for places with more width than height.
public struct FreshnessMeter: View {
    @Environment(\.adhousedTheme) private var theme
    private let fill: Double
    private let stage: FreshnessStage
    private let height: CGFloat

    public init(fill: Double, stage: FreshnessStage, height: CGFloat = 6) {
        self.fill = fill
        self.stage = stage
        self.height = height
    }

    public var body: some View {
        let color = theme.color(for: stage)
        let radius = theme.isTerminalHUD ? 2 : height / 2
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: radius).fill(color.opacity(0.2))
                RoundedRectangle(cornerRadius: radius)
                    .fill(color)
                    .frame(width: max(height, proxy.size.width * min(1, max(0, fill))))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}
