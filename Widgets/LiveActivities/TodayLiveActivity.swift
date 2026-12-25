import ActivityKit
import ADHOUSEDCore
import SwiftUI
import WidgetKit

/// Today's chores, one after the other.
struct TodayLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TodayActivityAttributes.self) { context in
            let _ = LiveActivitySettings.refresh()
            LiveActivityTodayView(context.state, isStale: context.isStale)
                .widgetURL(context.url)
        } dynamicIsland: { context in
            LiveActivitySettings.refresh()
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { context.island(.leading) }
                DynamicIslandExpandedRegion(.trailing) { context.island(.trailing) }
                DynamicIslandExpandedRegion(.center) { context.island(.center) }
                DynamicIslandExpandedRegion(.bottom) { context.island(.bottom) }
            } compactLeading: {
                context.island(.compactLeading)
            } compactTrailing: {
                context.island(.compactTrailing)
            } minimal: {
                context.island(.minimal)
            }
            .widgetURL(context.url)
            .keylineTint(context.state.look.keylineTint)
        }
        .supplementalActivityFamilies([.small, .medium])
    }
}

@MainActor
private extension ActivityViewContext<TodayActivityAttributes> {
    var url: URL { state.url(isStale: isStale) }

    func island(_ part: LiveActivityIslandPart) -> some View {
        LiveActivityTodayIsland(state, isStale: isStale, part: part)
    }
}
