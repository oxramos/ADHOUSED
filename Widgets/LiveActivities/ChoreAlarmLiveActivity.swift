import ActivityKit
import ADHOUSEDCore
import AlarmKit
import SwiftUI
import WidgetKit

/// A chore's alarm.
struct ChoreAlarmLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<ChoreAlarmMetadata>.self) { context in
            let _ = LiveActivitySettings.refresh()
            LiveActivityAlarmView(context.attributes.metadata, mode: context.state.mode)
        } dynamicIsland: { context in
            LiveActivitySettings.refresh()
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { context.island(.leading) }
                DynamicIslandExpandedRegion(.center) { context.island(.center) }
            } compactLeading: {
                context.island(.compactLeading)
            } compactTrailing: {
                context.island(.compactTrailing)
            } minimal: {
                context.island(.minimal)
            }
            .keylineTint(context.attributes.tintColor)
        }
    }
}

@MainActor
private extension ActivityViewContext<AlarmAttributes<ChoreAlarmMetadata>> {
    func island(_ part: LiveActivityIslandPart) -> some View {
        LiveActivityAlarmIsland(attributes.metadata, mode: state.mode, part: part)
    }
}
