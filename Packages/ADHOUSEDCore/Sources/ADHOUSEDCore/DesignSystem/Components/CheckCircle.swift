import SwiftUI

/// The round "done" control. The drawing is separate from `CheckCircleButton` so widgets can put it
/// inside a `Button(intent:)`.
public struct CheckCircle: View {
    @Environment(\.adhousedTheme) private var theme
    private let isDone: Bool
    private let color: Color?
    private let size: CGFloat

    public init(isDone: Bool, color: Color? = nil, size: CGFloat = 28) {
        self.isDone = isDone
        self.color = color
        self.size = size
    }

    public var body: some View {
        let tint = isDone ? theme.freshColor : (color ?? theme.accentPrimary)
        ZStack {
            outline.fill(tint.opacity(isDone ? 1 : 0.1))
            outline.strokeBorder(tint, lineWidth: max(1.8, size * 0.075))
            Image(systemName: "checkmark")
                .font(.system(size: size * 0.48, weight: .bold))
                .foregroundStyle(isDone ? theme.onFresh : tint)
                .opacity(isDone ? 1 : 0.55)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var outline: RoundedRectangle {
        // Terminal and brutalist themes use a squared checkbox.
        let isSquared = theme.isTerminalHUD || theme.usesHardOffsetShadow
        return RoundedRectangle(cornerRadius: isSquared ? size * 0.26 : size / 2, style: isSquared ? .continuous : .circular)
    }
}

/// Completes a chore. The visible circle is small; the target is always at least 44 points.
public struct CheckCircleButton: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let choreTitle: String
    private let isDone: Bool
    private let color: Color?
    private let action: () -> Void

    public init(choreTitle: String, isDone: Bool = false, color: Color? = nil, action: @escaping () -> Void) {
        self.choreTitle = choreTitle
        self.isDone = isDone
        self.color = color
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            CheckCircle(isDone: isDone, color: color)
                .scaleEffect(isDone && !reduceMotion ? 1.08 : 1)
                .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.5), value: isDone)
                .frame(width: 48, height: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isDone ? "\(choreTitle), done" : "Mark \(choreTitle) done")
    }
}
