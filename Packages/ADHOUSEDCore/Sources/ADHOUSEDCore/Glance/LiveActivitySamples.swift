#if os(iOS)
import Foundation

/// The same chore at the same moment for as long as the app runs, so that nothing moves in a preview.
enum LiveActivitySample {
    static let choreID = UUID()
    static let time = Date.now
}

extension TodayActivityState {
    /// Two chores done, three to go.
    static func sample(look: LiveActivityLook) -> TodayActivityState {
        TodayActivityState(
            chore: Chore(
                id: LiveActivitySample.choreID,
                title: "Load the dishwasher",
                iconSymbol: "dishwasher.fill",
                room: .kitchen,
                minutes: 5,
                timerMinutes: 5,
                fill: 0,
                stage: .dueToday,
                firstStep: nil
            ),
            remainingCount: 3,
            doneCount: 2,
            look: look
        )
    }
}

extension FocusTimerActivityState {
    /// Ten minutes for the bathroom sink, with a little over six left.
    static func sample(look: LiveActivityLook) -> FocusTimerActivityState {
        let start = LiveActivitySample.time.addingTimeInterval(-228)
        return FocusTimerActivityState(
            choreTitle: "Clean the bathroom sink",
            iconSymbol: "sink.fill",
            phase: .running(start: start, end: start.addingTimeInterval(600)),
            nextStep: "Wipe the faucet",
            look: look
        )
    }
}
#endif
