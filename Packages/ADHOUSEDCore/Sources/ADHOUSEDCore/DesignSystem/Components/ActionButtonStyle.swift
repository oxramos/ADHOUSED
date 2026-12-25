import SwiftUI

/// The app's button style. One `.primary` per screen; everything else is `.secondary` or `.quiet`.
///
///     Button("Done") { … }.buttonStyle(.ad(.primary, size: .large, expands: true))
public struct ActionButtonStyle: ButtonStyle {
    public enum Kind: Sendable {
        /// Filled with the theme's accent (or `tint`).
        case primary
        /// Lightly tinted surface.
        case secondary
        /// Text only.
        case quiet
        /// Removing or ending something.
        case destructive
    }

    public enum Size: Sendable {
        case large, regular, small

        var height: CGFloat {
            switch self {
            case .large: 54
            case .regular: 46
            case .small: 36
            }
        }

        var horizontalPadding: CGFloat {
            switch self {
            case .large: 22
            case .regular: 18
            case .small: 13
            }
        }

        var textStyle: ThemeTextStyle {
            switch self {
            case .large: .cardTitle
            case .regular: .bodyStrong
            case .small: .pillLabel
            }
        }
    }

    @Environment(\.adhousedTheme) private var theme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let kind: Kind
    let size: Size
    let expands: Bool
    let tint: Color?

    public init(_ kind: Kind, size: Size = .regular, expands: Bool = false, tint: Color? = nil) {
        self.kind = kind
        self.size = size
        self.expands = expands
        self.tint = tint
    }

    public func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let shape = theme.controlShape
        let depth: CGFloat = theme.usesHardOffsetShadow && kind != .quiet ? 3 : 0

        configuration.label
            .labelStyle(.adButton)
            .themeFont(size.textStyle, in: theme)
            .foregroundStyle(foreground)
            .multilineTextAlignment(.center)
            .padding(.horizontal, kind == .quiet ? 10 : size.horizontalPadding)
            .padding(.vertical, 6)
            .frame(maxWidth: expands ? .infinity : nil, minHeight: size.height)
            .background {
                ZStack {
                    if depth > 0 {
                        shape.fill(theme.borderInk).offset(x: depth, y: depth)
                        // The shadow is solid, and would show through a light tint.
                        shape.fill(theme.cardSurface)
                    }
                    shape.fill(background)
                    if theme.usesHardOffsetShadow && kind != .quiet {
                        shape.strokeBorder(theme.borderInk, lineWidth: theme.cardBorderWidth)
                    } else if theme.isTerminalHUD && kind != .quiet {
                        shape.strokeBorder(outline, lineWidth: 1)
                    }
                }
                .offset(x: pressed ? depth : 0, y: pressed ? depth : 0)
            }
            // Small buttons still get a 44 point target.
            .padding(.vertical, max(0, (44 - size.height) / 2))
            .contentShape(Rectangle())
            .opacity(isEnabled ? (pressed ? 0.82 : 1) : 0.45)
            .scaleEffect(pressed && !reduceMotion && depth == 0 ? 0.975 : 1)
            .animation(reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.7), value: pressed)
    }

    private var tintColor: Color {
        tint ?? (kind == .destructive ? theme.urgentColor : theme.accentPrimary)
    }

    private var foreground: Color {
        switch kind {
        case .primary: tint.map { Color.idealForeground(on: $0) } ?? theme.onAccentPrimary
        case .secondary: theme.primaryInk
        case .quiet: theme.accentInk
        case .destructive: theme.urgentInk
        }
    }

    private var background: Color {
        switch kind {
        case .primary: tintColor
        case .secondary, .destructive: tintColor.opacity(theme.isDark ? 0.18 : 0.12)
        case .quiet: .clear
        }
    }

    private var outline: Color {
        kind == .primary ? .white.opacity(0.18) : tintColor.opacity(0.4)
    }
}

/// Icon and text sit closer together than in the system style, which suits short button labels.
private struct ActionButtonLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 7) {
            configuration.icon.imageScale(.medium)
            configuration.title
        }
    }
}

private extension LabelStyle where Self == ActionButtonLabelStyle {
    static var adButton: ActionButtonLabelStyle { ActionButtonLabelStyle() }
}

public extension ButtonStyle where Self == ActionButtonStyle {
    static func ad(
        _ kind: ActionButtonStyle.Kind,
        size: ActionButtonStyle.Size = .regular,
        expands: Bool = false,
        tint: Color? = nil
    ) -> ActionButtonStyle {
        ActionButtonStyle(kind, size: size, expands: expands, tint: tint)
    }
}

/// Whole rows and cards that act as buttons: they dim and settle slightly instead of flashing.
public struct PressableRowStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.7 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1)
            .animation(reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.75), value: configuration.isPressed)
    }
}

public extension ButtonStyle where Self == PressableRowStyle {
    static var pressableRow: PressableRowStyle { PressableRowStyle() }
}
