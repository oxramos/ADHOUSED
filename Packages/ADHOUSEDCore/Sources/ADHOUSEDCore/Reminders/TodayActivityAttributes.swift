#if os(iOS)
import ActivityKit
import Foundation

/// Today's chores on the Lock Screen and in the Dynamic Island. One activity goes from chore to chore as they get done.
public struct TodayActivityAttributes: ActivityAttributes, Sendable {
    public typealias ContentState = TodayActivityState

    /// When the activity started, or is going to. The system ends activities after eight hours, so its age matters.
    let start: Date
}
#endif
