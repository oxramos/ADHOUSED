import ADHOUSEDCore
import SwiftUI

/// The time left as a colored slice that shrinks, like a Time Timer, so it can be read from across the room.
struct TimerDisk: View {
    let timer: FocusTimerSession
    let isTimeUp: Bool
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                TimerDiskFace()
                MinuteMarks(minutes: Int((timer.plannedSeconds / 60).rounded()))
                    .stroke(
                        theme.secondaryInk.opacity(0.7),
                        style: StrokeStyle(lineWidth: side * 0.008, lineCap: .round)
                    )
                    .padding(side * 0.03)
                timeLeft
                    .padding(side * 0.095)
                hub(size: side * 0.34)
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    @ViewBuilder
    private var timeLeft: some View {
        if isTimeUp {
            TimeUpGlow().transition(.opacity)
        } else {
            // Fifteen updates a second already look smooth at this speed, and they spare the battery.
            TimelineView(.animation(minimumInterval: 1.0 / 15, paused: timer.isPaused)) { timeline in
                ZStack {
                    Circle().fill(theme.accentPrimary.opacity(theme.isDark ? 0.18 : 0.12))
                    TimeSlice(fraction: timer.fractionRemaining(at: timeline.date))
                        .fill(theme.accentPrimary)
                        .opacity(timer.isPaused ? 0.6 : 1)
                }
            }
            // Adding time makes the slice grow instead of jump.
            .animation(reduceMotion ? nil : .smooth(duration: 0.6), value: timer.endsAt)
            .transition(.opacity)
        }
    }

    private func hub(size: CGFloat) -> some View {
        ZStack {
            Circle().fill(theme.cardSurface)
            Circle().strokeBorder(theme.hairline, lineWidth: theme.cardBorderWidth)
            ChoreGlyph(iconSymbol: timer.iconSymbol, color: theme.primaryInk, size: size * 0.46)
        }
        .frame(width: size, height: size)
    }
}

/// The round card behind the slice, bordered and shaded like the theme's other cards.
private struct TimerDiskFace: View {
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        ZStack {
            if theme.usesHardOffsetShadow {
                Circle()
                    .fill(theme.hardShadowColor)
                    .offset(x: theme.hardShadowOffset, y: theme.hardShadowOffset)
            }
            Circle()
                .fill(theme.cardElevatedSurface)
                .shadow(color: castsSoftShadow ? .black.opacity(0.09) : .clear, radius: 18, y: 8)
            if theme.isTerminalHUD {
                Circle().strokeBorder(theme.focusGradient, lineWidth: 2)
            } else {
                Circle().strokeBorder(theme.hairline, lineWidth: theme.cardBorderWidth)
            }
        }
    }

    private var castsSoftShadow: Bool {
        !theme.usesHardOffsetShadow && !theme.isTerminalHUD && !theme.isDark
    }
}

/// Time is up: the slice's place breathes slowly. Nothing flashes and nothing turns red.
private struct TimeUpGlow: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let glow = Circle().fill(theme.accentPrimary)
        if reduceMotion {
            glow.opacity(0.4)
        } else {
            glow.phaseAnimator([false, true]) { content, isExhaling in
                content
                    .opacity(isExhaling ? 0.22 : 0.5)
                    .scaleEffect(isExhaling ? 0.94 : 1)
            } animation: { _ in
                .easeInOut(duration: 2.4)
            }
        }
    }
}

/// A slice that starts at the top and covers a share of the circle, clockwise.
private struct TimeSlice: Shape {
    var fraction: Double

    var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width, rect.height) / 2
        let center = CGPoint(x: rect.midX, y: rect.midY)
        guard fraction > 0 else { return Path() }
        guard fraction < 1 else {
            return Path(ellipseIn: CGRect(
                x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2
            ))
        }
        var path = Path()
        path.move(to: center)
        path.addArc(
            center: center,
            radius: radius,
            startAngle: .degrees(-90),
            endAngle: .degrees(-90 + 360 * fraction),
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

/// One mark per minute around the rim, or every five on long timers, so what's left can be counted too.
private struct MinuteMarks: Shape {
    let minutes: Int

    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width, rect.height) / 2
        let center = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()
        for minute in stride(from: 0, to: minutes, by: minutes > 15 ? 5 : 1) {
            let angle = Double(minute) / Double(minutes) * 2 * .pi - .pi / 2
            let direction = CGPoint(x: cos(angle), y: sin(angle))
            path.move(to: CGPoint(x: center.x + direction.x * radius * 0.93, y: center.y + direction.y * radius * 0.93))
            path.addLine(to: CGPoint(x: center.x + direction.x * radius, y: center.y + direction.y * radius))
        }
        return path
    }
}
