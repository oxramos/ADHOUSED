import Foundation

/// What a chore timer's Live Activity says.
public struct FocusTimerActivityState: Codable, Hashable, Sendable {
    enum Phase: Codable, Hashable, Sendable {
        /// The system animates the countdown between these dates. After `end` the activity is stale: time's up.
        case running(start: Date, end: Date)
        case paused(secondsLeft: Int, fractionLeft: Double)
        case done(minutesSpent: Int)
    }

    var choreTitle: String
    var iconSymbol: String
    var phase: Phase
    var nextStep: String?
    public internal(set) var look: LiveActivityLook
}

extension FocusTimerActivityState {
    /// What there is to see. Nobody updates the activity when the time runs out, so that has to show by itself.
    enum Face: Equatable {
        case running(ClosedRange<Date>)
        case paused(secondsLeft: Int, fractionLeft: Double)
        case timeIsUp
        case done(minutes: Int)
    }

    func face(isStale: Bool, now: Date = .now) -> Face {
        switch phase {
        case .running(let start, let end):
            isStale || end <= now ? .timeIsUp : .running(min(start, end)...end)
        case .paused(let seconds, let fraction):
            seconds > 0 ? .paused(secondsLeft: seconds, fractionLeft: fraction) : .timeIsUp
        case .done(let minutes):
            .done(minutes: minutes)
        }
    }
}
