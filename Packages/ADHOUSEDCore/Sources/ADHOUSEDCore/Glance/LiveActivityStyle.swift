#if os(iOS)
import SwiftUI
import WidgetKit

extension View {
    /// Draws a Live Activity in its theme on the Lock Screen, in StandBy, on a watch or in a car.
    func liveActivityCard(_ look: LiveActivityLook) -> some View {
        modifier(LiveActivityCardStyle(look: look))
    }

    /// Draws a part of the Dynamic Island in the dark side of the theme.
    func liveActivityIsland(_ look: LiveActivityLook) -> some View {
        modifier(LiveActivityIslandStyle(look: look))
    }
}

private struct LiveActivityCardStyle: ViewModifier {
    @Environment(\.activityFamily) private var activityFamily
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isActivityFullscreen) private var isActivityFullscreen
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    @Environment(\.showsWidgetContainerBackground) private var showsWidgetContainerBackground
    @Environment(\.widgetRenderingMode) private var widgetRenderingMode
    let look: LiveActivityLook

    func body(content: Content) -> some View {
        let theme = theme
        let tint = backgroundTint(in: theme)
        content
            .environment(\.adhousedTheme, theme)
            .transformEnvironment(\.liveActivitySetting) { setting in
                setting.isDimmed = isLuminanceReduced
                setting.hasColor = hasColor
            }
            // The system changes its background at another moment than the content when the screen lights up or dims.
            // The content brings the same one, so its text is always on the color it was made for.
            .background { if drawsBackground { tint } }
            .activityBackgroundTint(tint)
            .activitySystemActionForegroundColor(theme.primaryInk)
    }

    private var theme: ADHOUSEDThemeTokens {
        guard hasColor else { return look.themeOnBlack.tinted }
        if isActivityFullscreen || !showsWidgetContainerBackground { return look.themeOnBlack }
        var look = look
        // A watch is always dark and a car follows the light outside, whatever the phone looks like.
        if activityFamily == .small { look.prefersDark = nil }
        let theme = look.theme(in: colorScheme)
        // On the Always On display a light card would be a lamp.
        return isLuminanceReduced && !theme.isDark ? look.themeOnBlack : theme
    }

    /// Not on tinted and clear Lock Screens.
    private var hasColor: Bool { widgetRenderingMode == .fullColor }

    /// Only on the Lock Screen, where the content reaches the edges of the card.
    private var drawsBackground: Bool { activityFamily == .medium && !isActivityFullscreen }

    /// `nil` leaves the background to the system.
    private func backgroundTint(in theme: ADHOUSEDThemeTokens) -> Color? {
        // Where everything has one color, a solid card would swallow the text on it.
        guard hasColor else { return nil }
        // In StandBy the system's background blends in with the edges of the screen. It's black only in dark mode.
        if isActivityFullscreen { return colorScheme == .dark ? nil : .black }
        return theme.canvasBackground
    }
}

private struct LiveActivityIslandStyle: ViewModifier {
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    let look: LiveActivityLook

    func body(content: Content) -> some View {
        content
            .environment(\.adhousedTheme, look.themeOnBlack)
            .transformEnvironment(\.liveActivitySetting) { $0.isDimmed = isLuminanceReduced }
            // The island doesn't grow with the text, so there's only room for the usual size.
            .dynamicTypeSize(...DynamicTypeSize.large)
    }
}
#endif
