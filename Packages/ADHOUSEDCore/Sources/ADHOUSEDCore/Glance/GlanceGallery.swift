#if DEBUG && os(iOS)
import SwiftUI

/// What ADHOUSED shows outside the app, with the chores that are in the home right now.
///
/// Launch arguments can't put a widget on a Home Screen or lock an iPhone, so this is where pictures of them come from.
public struct GlanceGallery: View {
    public enum Page: String, CaseIterable, Sendable {
        case widgets
        case largeWidgets = "large-widgets"
        case tintedWidgets = "tinted-widgets"
        case activities
        case islands
    }

    @Environment(\.colorScheme) private var colorScheme
    private let page: Page
    private let look = WidgetLook.current

    public init(_ page: Page) {
        self.page = page
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                switch page {
                case .widgets: widgets
                case .largeWidgets: largeWidgets
                case .tintedWidgets: tintedWidgets
                case .activities: activities
                case .islands: islands
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }
        .background {
            LinearGradient(
                colors: [Color(hex: "#7C8DA6"), Color(hex: "#3E4A60")],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        }
        .preferredColorScheme(look.fixedAppearanceIsDark.map { $0 ? .dark : .light })
    }

    // MARK: Widgets

    private var chores: WidgetChoresContent { chores(.dueToday) }
    private var rooms: WidgetHomeContent { WidgetTimelines.rooms().current.content }

    private func chores(_ scope: WidgetSelection.Scope) -> WidgetChoresContent {
        WidgetTimelines.chores(showing: WidgetSelection(scope)).current.content
    }

    @ViewBuilder private var widgets: some View {
        HStack(spacing: 22) {
            GalleryWidget(.small, look: look) { WidgetChoresView(chores, layout: .small) }
            GalleryWidget(.small, look: look) { WidgetHomeView(rooms, layout: .small) }
        }
        GalleryWidget(.medium, look: look) { WidgetChoresView(chores, layout: .medium) }
        GalleryWidget(.medium, look: look) { WidgetHomeView(rooms, layout: .medium) }
        HStack(spacing: 22) {
            GalleryWidget(.small, look: look) { WidgetChoresView(chores(.oneChore(nil)), layout: .small) }
            GalleryWidget(.small, look: look) { WidgetChoresView(chores(.quickOnes), layout: .small) }
        }
    }

    @ViewBuilder private var largeWidgets: some View {
        GalleryWidget(.large, look: look) { WidgetChoresView(chores, layout: .large) }
        GalleryWidget(.large, look: look) { WidgetChoresView(chores(.room(.kitchen)), layout: .large) }
    }

    @ViewBuilder private var tintedWidgets: some View {
        VStack(spacing: 10) {
            GalleryWidget(.inline, look: look, surface: .vibrant) { WidgetChoresView(chores, layout: .inline) }
            HStack(spacing: 12) {
                GalleryWidget(.rectangular, look: look, surface: .vibrant) {
                    WidgetChoresView(chores, layout: .rectangular)
                }
                GalleryWidget(.circular, look: look, surface: .vibrant) { WidgetChoresView(chores, layout: .circular) }
                GalleryWidget(.circular, look: look, surface: .vibrant) { WidgetHomeView(rooms, layout: .circular) }
            }
        }
        .padding(.vertical, 24)
        HStack(spacing: 22) {
            GalleryWidget(.small, look: look, surface: .tinted) { WidgetChoresView(chores, layout: .small) }
            GalleryWidget(.small, look: look, surface: .tinted) { WidgetHomeView(rooms, layout: .small) }
        }
        GalleryWidget(.medium, look: look, surface: .tinted) { WidgetChoresView(chores, layout: .medium) }
    }

    // MARK: Live Activities

    @ViewBuilder private var activities: some View {
        let today = TodayActivityState.sample(look: .current)
        let timer = FocusTimerActivityState.sample(look: .current)
        todayCard(today)
        todayCard(today.changing {
            $0.justFinished = .init(id: UUID(), title: "Wipe the counters", undoUntil: .distantFuture)
        })
        todayCard(today.changing { $0.pausedUntil = LiveActivitySample.time.addingTimeInterval(3 * 3600) })
        todayCard(today.changing { ($0.chore, $0.remainingCount, $0.doneCount) = (nil, 0, 5) })
        timerCard(timer)
        timerCard(timer.changing { $0.phase = .paused(secondsLeft: 192, fractionLeft: 0.6) })
        timerCard(timer.changing { $0.phase = .running(start: .distantPast, end: LiveActivitySample.time) })
        timerCard(timer.changing { $0.phase = .done(minutesSpent: 9) })
    }

    private func todayCard(_ state: TodayActivityState) -> some View {
        GalleryActivity(look: state.look) { LiveActivityTodayCard(state: state, phase: state.phase(isStale: false)) }
    }

    private func timerCard(_ state: FocusTimerActivityState) -> some View {
        GalleryActivity(look: state.look) {
            LiveActivityTimerCard(
                state: state,
                choreID: LiveActivitySample.choreID,
                face: state.face(isStale: false, now: LiveActivitySample.time)
            )
        }
    }

    @ViewBuilder private var islands: some View {
        LiveActivityPreview(.today, placement: .dynamicIsland).padding(.horizontal, 12)
        LiveActivityPreview(.timer, placement: .dynamicIsland).padding(.horizontal, 12)
    }
}

/// A widget at the size it has on an iPhone with a 6.1-inch screen.
private struct GalleryWidget<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    private let layout: WidgetLayout
    private let look: WidgetLook
    private let surface: WidgetSurface
    private let content: Content

    init(
        _ layout: WidgetLayout,
        look: WidgetLook,
        surface: WidgetSurface = .themed,
        @ViewBuilder content: () -> Content
    ) {
        self.layout = layout
        self.look = look
        self.surface = surface
        self.content = content()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        content
            .padding(isOnLockScreen ? 0 : 16)
            .frame(width: size.width, height: size.height)
            .background {
                switch (surface, layout) {
                case (.themed, _): WidgetBackground()
                case (_, .circular): Circle().fill(.white.opacity(0.16))
                case (.vibrant, _): Color.clear
                default: Color.white.opacity(0.14)
                }
            }
            .containerShape(shape)
            .clipShape(isOnLockScreen ? AnyShape(Rectangle()) : AnyShape(shape))
            .environment(\.widgetSurface, surface)
            .environment(\.adhousedTheme, look.theme(on: surface, systemScheme: colorScheme))
    }

    private var isOnLockScreen: Bool { surface == .vibrant }

    private var size: CGSize {
        switch layout {
        case .small: CGSize(width: 158, height: 158)
        case .medium: CGSize(width: 338, height: 158)
        case .large: CGSize(width: 338, height: 354)
        case .extraLarge: CGSize(width: 338, height: 550)
        case .rectangular: CGSize(width: 160, height: 72)
        case .circular: CGSize(width: 72, height: 72)
        case .inline: CGSize(width: 257, height: 26)
        }
    }
}

/// A Live Activity on its card, as wide as on a Lock Screen.
private struct GalleryActivity<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let look: LiveActivityLook
    @ViewBuilder let content: Content

    var body: some View {
        let theme = look.theme(in: colorScheme)
        content
            .background(theme.canvasBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .environment(\.liveActivitySetting, LiveActivitySetting(frozenTime: LiveActivitySample.time))
            .environment(\.adhousedTheme, theme)
            .padding(.horizontal, 12)
    }
}

private extension TodayActivityState {
    func changing(_ change: (inout Self) -> Void) -> Self {
        var copy = self
        change(&copy)
        return copy
    }
}

private extension FocusTimerActivityState {
    func changing(_ change: (inout Self) -> Void) -> Self {
        var copy = self
        change(&copy)
        return copy
    }
}
#endif
