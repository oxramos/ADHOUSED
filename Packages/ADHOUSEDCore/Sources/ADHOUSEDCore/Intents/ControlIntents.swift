import AppIntents
import Foundation

// The switches behind the controls in Control Center. The system passes in the state someone switched to, and asks the
// control for its real state again as soon as the intent is done.

/// On starts a timer for whatever is up next. Off stops the one that's running.
public struct SetTimerRunningIntent: SetValueIntent, ChoreActionIntentProtocol {
    public static let title: LocalizedStringResource = "Start or stop the chore timer"
    public static let isDiscoverable = false

    @Parameter(title: "Running")
    public var value: Bool

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        let timer = FocusTimerController.shared
        if value {
            let context = try IntentHome.open()
            // The control can lag behind a timer that was just started somewhere else. That one goes on.
            guard timer.session == nil else { return .result() }
            await timer.start(try IntentHome.upNext(in: context)).value
        } else {
            timer.reload()
            await timer.cancel().value
        }
        IntentHome.reloadControls()
        return .result()
    }
}

/// On stops every chore reminder for a few hours. Off turns them back on.
public struct SetRemindersPausedIntent: SetValueIntent, ChoreActionIntentProtocol {
    public static let title: LocalizedStringResource = "Pause or resume chore reminders"
    public static let isDiscoverable = false

    static let pauseMinutes = 3 * 60

    @Parameter(title: "Paused")
    public var value: Bool

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        let context = try IntentHome.open()
        if value {
            try TaskActionService.pauseReminders(
                scope: .entireHousehold,
                durationMinutes: Self.pauseMinutes,
                in: context
            )
        } else if let window = ADHOUSEDPreferences.shared.activeVacationBreak(at: .now) {
            // Someone planned this break. A stray tap in Control Center shouldn't throw it away.
            throw ChoreIntentError.onBreak(until: window.endDate)
        } else {
            try TaskActionService.clearAwayPause(in: context)
        }
        await IntentHome.finishFollowUp()
        return .result()
    }
}
