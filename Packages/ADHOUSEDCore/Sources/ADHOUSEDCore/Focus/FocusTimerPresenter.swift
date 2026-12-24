import Foundation
import UserNotifications
#if os(iOS)
import ActivityKit
#endif

/// Mirrors the running timer outside the app: its Live Activity and the alert when time is up.
@MainActor
enum FocusTimerPresenter {
    static let alertIdentifier = "adhoused.timer.end"

    static func show(_ session: FocusTimerSession?, ending: FocusTimerController.Ending?) async {
        await updateEndAlert(for: session)
        #if os(iOS)
        await updateLiveActivity(for: session, ending: ending)
        #endif
    }

    // MARK: Alert

    private static func updateEndAlert(for session: FocusTimerSession?) async {
        guard NagBudgetScheduler.canAccessNotificationCenter else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [alertIdentifier])
        center.removeDeliveredNotifications(withIdentifiers: [alertIdentifier])

        guard let session, !session.isPaused else { return }
        let seconds = session.remaining()
        guard seconds >= 1 else { return }

        let content = UNMutableNotificationContent()
        content.title = "Time's up"
        content.body = "\(session.taskTitle): finished, or a little longer?"
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        content.categoryIdentifier = NagNotificationConstants.timerCategoryIdentifier
        content.threadIdentifier = NagNotificationConstants.timerCategoryIdentifier
        content.userInfo = ["taskID": session.taskID.uuidString]
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        try? await center.add(UNNotificationRequest(identifier: alertIdentifier, content: content, trigger: trigger))
    }

    // MARK: Live Activity

    #if os(iOS)
    private static func updateLiveActivity(
        for session: FocusTimerSession?,
        ending: FocusTimerController.Ending?
    ) async {
        let activities = Activity<FocusTimerActivityAttributes>.activities
        guard let session else {
            for activity in activities { await end(activity, ending: ending) }
            return
        }

        for activity in activities where activity.attributes.choreID != session.taskID {
            await activity.end(nil, dismissalPolicy: .immediate)
        }

        let content = content(for: session)
        if let current = activities.first(where: { $0.attributes.choreID == session.taskID && $0.activityState != .ended }) {
            await current.update(content)
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
            let attributes = FocusTimerActivityAttributes(
                choreID: session.taskID,
                choreTitle: session.taskTitle,
                iconSymbol: session.iconSymbol,
                roomTitle: session.room.title
            )
            _ = try? Activity.request(attributes: attributes, content: content, pushType: nil)
        }
    }

    private static func content(
        for session: FocusTimerSession
    ) -> ActivityContent<FocusTimerActivityAttributes.ContentState> {
        let span = session.countdownInterval
        let phase: FocusTimerActivityAttributes.ContentState.Phase = session.isPaused
            ? .paused(secondsLeft: Int(session.remaining()), fractionLeft: session.fractionRemaining())
            : .running(start: span.lowerBound, end: span.upperBound)
        return ActivityContent(
            state: state(phase: phase, nextStep: session.nextStep),
            staleDate: session.isPaused ? nil : session.endsAt,
            // A running timer matters more than the day's list.
            relevanceScore: 100
        )
    }

    private static func end(
        _ activity: Activity<FocusTimerActivityAttributes>,
        ending: FocusTimerController.Ending?
    ) async {
        guard case .choreDone(let minutes) = ending else {
            await activity.end(nil, dismissalPolicy: .immediate)
            return
        }
        let final = ActivityContent(state: state(phase: .done(minutesSpent: minutes), nextStep: nil), staleDate: nil)
        await activity.end(final, dismissalPolicy: .after(.now.addingTimeInterval(6)))
    }

    private static func state(
        phase: FocusTimerActivityAttributes.ContentState.Phase,
        nextStep: String?
    ) -> FocusTimerActivityAttributes.ContentState {
        let preferences = ADHOUSEDPreferences.shared
        return .init(
            phase: phase,
            nextStep: nextStep,
            themePresetRaw: preferences.themePreset.rawValue,
            prefersDark: preferences.fixedAppearanceIsDark
        )
    }
    #endif
}
