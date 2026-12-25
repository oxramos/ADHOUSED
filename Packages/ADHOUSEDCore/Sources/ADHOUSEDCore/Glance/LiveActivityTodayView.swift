#if os(iOS)
import SwiftUI
import WidgetKit

/// Today's Live Activity everywhere but in the Dynamic Island: on the Lock Screen, in StandBy, on a watch and in a car.
public struct LiveActivityTodayView: View {
    @Environment(\.activityFamily) private var activityFamily
    private let state: TodayActivityState
    private let phase: TodayActivityState.Phase

    public init(_ state: TodayActivityState, isStale: Bool) {
        self.state = state
        phase = state.phase(isStale: isStale)
    }

    public var body: some View {
        Group {
            if activityFamily == .small {
                LiveActivityTodaySmall(state: state, phase: phase)
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
            } else {
                LiveActivityTodayCard(state: state, phase: phase)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            }
        }
        .liveActivityCard(state.look)
    }
}
#endif
