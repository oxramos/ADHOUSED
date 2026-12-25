import SwiftUI

public extension ADHOUSEDThemeTokens {
    func cardShape(compact: Bool = false) -> RoundedRectangle {
        let radius = compact ? max(isTerminalHUD ? 7 : 12, cardCornerRadius - (isTerminalHUD ? 2 : 6)) : cardCornerRadius
        return RoundedRectangle(cornerRadius: radius, style: .continuous)
    }

    /// Buttons, chips and fields. Large radii read as capsules.
    var controlShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: pillCornerRadius, style: .continuous)
    }

    var focusGradient: LinearGradient {
        LinearGradient(colors: focusGradientColors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// Quiet separation between a surface and what's behind it.
    var hairline: Color {
        borderInk.opacity(isTerminalHUD || usesHardOffsetShadow ? 1 : 0.7)
    }
}

/// How strongly a card asks for attention.
public enum CardEmphasis: Equatable, Sendable {
    case normal
    /// The one thing to look at. Terminal themes draw it like the focused window of a tiling desktop.
    case focused
    /// A message in a status or accent color.
    case tinted(Color)
}

private struct CardStyleModifier: ViewModifier {
    @Environment(\.adhousedTheme) private var theme
    let emphasis: CardEmphasis
    let padding: CGFloat
    let compact: Bool

    func body(content: Content) -> some View {
        let shape = theme.cardShape(compact: compact)
        content
            .padding(padding)
            .background { surface(shape) }
            .overlay { border(shape) }
            .contentShape(shape)
    }

    @ViewBuilder
    private func surface(_ shape: RoundedRectangle) -> some View {
        if theme.usesHardOffsetShadow {
            let offset = compact ? 2.5 : theme.hardShadowOffset
            shape
                .fill(theme.hardShadowColor)
                .offset(x: offset, y: offset)
        }
        shape
            .fill(emphasis == .focused ? theme.cardElevatedSurface : theme.cardSurface)
            .shadow(color: ambientShadow, radius: emphasis == .focused ? 18 : 8, y: emphasis == .focused ? 8 : 3)
        if case .tinted(let tint) = emphasis {
            shape.fill(tint.opacity(theme.isDark ? 0.14 : 0.09))
        }
    }

    private var ambientShadow: Color {
        guard !theme.usesHardOffsetShadow, !theme.isTerminalHUD, !theme.isDark else { return .clear }
        return .black.opacity(emphasis == .focused ? 0.09 : 0.045)
    }

    @ViewBuilder
    private func border(_ shape: RoundedRectangle) -> some View {
        switch emphasis {
        case .focused where theme.isTerminalHUD:
            shape.strokeBorder(theme.focusGradient, lineWidth: 2)
        case .tinted(let tint) where !theme.usesHardOffsetShadow:
            shape.strokeBorder(tint.opacity(0.45), lineWidth: theme.cardBorderWidth)
        default:
            shape.strokeBorder(theme.hairline, lineWidth: theme.cardBorderWidth)
        }
    }
}

private struct InputFieldModifier: ViewModifier {
    @Environment(\.adhousedTheme) private var theme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 8 : 14, style: .continuous)
        content
            .foregroundStyle(theme.primaryInk)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(minHeight: 48)
            .background(theme.canvasSecondary, in: shape)
            .overlay { shape.strokeBorder(theme.hairline, lineWidth: 1) }
    }
}

/// The screen background: the theme's canvas with a faint wash of its accent at the top.
public struct ThemedCanvas: View {
    @Environment(\.adhousedTheme) private var theme

    public init() {}

    public var body: some View {
        theme.canvasBackground
            .overlay(alignment: .top) {
                LinearGradient(
                    colors: [theme.accentPrimary.opacity(theme.isDark ? 0.09 : 0.06), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 320)
            }
            .ignoresSafeArea()
    }
}

public extension View {
    /// Places the view on a themed card.
    func adCard(_ emphasis: CardEmphasis = .normal, padding: CGFloat = 16, compact: Bool = false) -> some View {
        modifier(CardStyleModifier(emphasis: emphasis, padding: padding, compact: compact))
    }

    func adhousedInputField() -> some View {
        modifier(InputFieldModifier())
    }

    func adhousedAnimation<V: Equatable>(_ animation: Animation?, value: V, reduceMotion: Bool) -> some View {
        self.animation(reduceMotion ? nil : animation, value: value)
    }
}
