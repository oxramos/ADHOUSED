import ActivityKit
import ADHOUSEDCore
import SwiftUI
import WidgetKit

/// A running chore timer.
struct TimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusTimerActivityAttributes.self) { context in
            let _ = LiveActivitySettings.refresh()
            LiveActivityTimerView(context.state, attributes: context.attributes, isStale: context.isStale)
                .widgetURL(AppRoute.timer.url)
        } dynamicIsland: { context in
            LiveActivitySettings.refresh()
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { context.island(.leading) }
                DynamicIslandExpandedRegion(.trailing) {
                    context.island(.trailing).dynamicIsland(verticalPlacement: .belowIfTooWide)
                }
                DynamicIslandExpandedRegion(.center) { context.island(.center) }
                DynamicIslandExpandedRegion(.bottom) { context.island(.bottom) }
            } compactLeading: {
                context.island(.compactLeading)
            } compactTrailing: {
                context.island(.compactTrailing)
            } minimal: {
                context.island(.minimal)
            }
            .widgetURL(AppRoute.timer.url)
            .keylineTint(context.state.look.keylineTint)
        }
        .supplementalActivityFamilies([.small, .medium])
    }
}

@MainActor
private extension ActivityViewContext<FocusTimerActivityAttributes> {
    func island(_ part: LiveActivityIslandPart) -> some View {
        LiveActivityTimerIsland(state, attributes: attributes, isStale: isStale, part: part)
    }
}
