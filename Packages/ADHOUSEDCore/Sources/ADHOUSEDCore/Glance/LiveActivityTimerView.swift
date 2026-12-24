#if os(iOS)
import SwiftUI
import WidgetKit

/// A chore timer's Live Activity everywhere but in the Dynamic Island: on the Lock Screen, in StandBy, on a watch and
/// in a car.
public struct LiveActivityTimerView: View {
    @Environment(\.activityFamily) private var activityFamily
    private let state: FocusTimerActivityState
    private let choreID: UUID
    private let face: FocusTimerActivityState.Face

    public init(_ state: FocusTimerActivityState, attributes: FocusTimerActivityAttributes, isStale: Bool) {
        self.state = state
        choreID = attributes.choreID
        face = state.face(isStale: isStale)
    }

    public var body: some View {
        Group {
            if activityFamily == .small {
                LiveActivityTimerSmall(state: state, choreID: choreID, face: face)
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
            } else {
                LiveActivityTimerCard(state: state, choreID: choreID, face: face)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            }
        }
        .liveActivityCard(state.look)
    }
}
#endif
