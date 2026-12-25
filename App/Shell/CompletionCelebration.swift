import ADHOUSEDCore
import SwiftUI

/// A short burst of confetti in the theme's colors after a chore is done. It never blocks touches.
struct CompletionCelebration: View {
    /// Changes once per completed chore.
    let trigger: Int
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @State private var startedAt: Date?

    private static let duration: TimeInterval = 1.4

    var body: some View {
        ZStack {
            if let startedAt {
                TimelineView(.animation) { timeline in
                    Canvas { context, size in
                        draw(in: &context, size: size, elapsed: timeline.date.timeIntervalSince(startedAt))
                    }
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: trigger) {
            if preferences.celebrationsEnabled && !reduceMotion { startedAt = .now }
        }
        .task(id: startedAt) {
            guard startedAt != nil else { return }
            try? await Task.sleep(for: .seconds(Self.duration))
            if !Task.isCancelled { startedAt = nil }
        }
    }

    private func draw(in context: inout GraphicsContext, size: CGSize, elapsed: TimeInterval) {
        let progress = elapsed / Self.duration
        guard (0...1).contains(progress) else { return }
        let colors = [theme.accentPrimary, theme.accentSecondary, theme.freshColor, theme.warmingColor]
        let origin = CGPoint(x: size.width / 2, y: size.height * 0.42)
        let isSquare = theme.isTerminalHUD || theme.usesHardOffsetShadow

        for index in 0..<44 {
            // Fixed pseudo-random spread per piece, so nothing jumps between frames.
            let seed = Double(index)
            let angle = seed * 2.39996
            let reach = 90 + (seed * 53).truncatingRemainder(dividingBy: 170)
            let eased = 1 - pow(1 - progress, 3)
            let x = origin.x + cos(angle) * reach * eased
            let y = origin.y + sin(angle) * reach * eased * 0.8 + 260 * progress * progress
            let side = 5 + (seed * 7).truncatingRemainder(dividingBy: 6)

            var piece = context
            piece.opacity = progress < 0.6 ? 1 : (1 - progress) / 0.4
            piece.translateBy(x: x, y: y)
            piece.rotate(by: .radians(angle + progress * 7))
            let rect = CGRect(x: -side / 2, y: -side / 2, width: side, height: side * (isSquare ? 1 : 0.6))
            let shape = isSquare ? Path(rect) : Path(roundedRect: rect, cornerRadius: side * 0.3)
            piece.fill(shape, with: .color(colors[index % colors.count]))
        }
    }
}
