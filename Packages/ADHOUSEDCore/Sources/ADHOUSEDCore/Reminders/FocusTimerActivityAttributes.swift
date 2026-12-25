#if os(iOS)
import ActivityKit
import Foundation

/// A running chore timer on the Lock Screen and in the Dynamic Island.
public struct FocusTimerActivityAttributes: ActivityAttributes, Sendable {
    public typealias ContentState = FocusTimerActivityState

    let choreID: UUID
}
#endif
