import SwiftUI
import ADHOUSEDCore

struct CompletionBurstView: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let isActive: Bool
    var tint: Color? = nil

    @State private var animateOut: Bool = false

    var body: some View {
        let resolvedTint = tint ?? theme.freshColor
        let lowMotion = reduceMotion || ADHOUSEDPreferences.shared.quietModeEnabled

        ZStack {
            if isActive {
                if lowMotion {
                    Circle()
                        .fill(resolvedTint.opacity(animateOut ? 0.0 : 0.28))
                        .frame(width: 56, height: 56)
                } else {
                    ForEach(0..<8, id: \.self) { idx in
                        let angle = Double(idx) * (.pi / 4.0)
                        let radius: CGFloat = animateOut ? 34 : 8
                        Circle()
                            .fill(idx % 2 == 0 ? resolvedTint : theme.accentPrimary)
                            .frame(width: animateOut ? 4 : 7, height: animateOut ? 4 : 7)
                            .offset(
                                x: cos(angle) * radius,
                                y: sin(angle) * radius
                            )
                            .opacity(animateOut ? 0.0 : 1.0)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .onChange(of: isActive) { _, active in
            if active {
                animateOut = false
                withAnimation(lowMotion ? .easeOut(duration: 0.45) : .spring(response: 0.48, dampingFraction: 0.68)) {
                    animateOut = true
                }
            } else {
                animateOut = false
            }
        }
    }
}
