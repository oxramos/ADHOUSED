import ADHOUSEDCore
import SwiftData
import UserNotifications

/// Carries out what someone chose on a notification: one of its buttons, or a tap that opens the chore.
///
/// The system wants its answers on the main thread, so both functions that give one are on the main actor.
final class NotificationHandler: NSObject, UNUserNotificationCenterDelegate, Sendable {
    @MainActor
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        let content = notification.request.content
        guard AppSession.shared.isTimerPresented else { return [.banner, .list, .sound] }
        // The timer screen says by itself that time is up.
        if content.categoryIdentifier == NagNotificationConstants.timerCategoryIdentifier { return [.sound] }
        // Someone in the middle of a chore can hear about the next one later, unless it's important.
        return content.interruptionLevel == .timeSensitive ? [.banner, .list, .sound] : [.list]
    }

    @MainActor
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let content = response.notification.request.content
        let payload = ReminderPayload(userInfo: content.userInfo)

        switch response.actionIdentifier {
        case UNNotificationDefaultActionIdentifier:
            let isTimerAlert = content.categoryIdentifier == NagNotificationConstants.timerCategoryIdentifier
            RouteInbox.shared.open(isTimerAlert ? .timer : payload.route)
        case _ where payload.isTest:
            // The buttons on a test reminder are only there to be seen.
            break
        case NagNotificationConstants.actionStart2MinTimer:
            guard let choreID = payload.choreIDs.first else { return }
            RouteInbox.shared.open(.startTimer(choreID: choreID, minutes: nil))
        case NagNotificationConstants.actionExtendTimer:
            FocusTimerController.shared.reload()
            await FocusTimerController.shared.extend(byMinutes: 5).value
        case let action:
            do {
                try change(payload.choreIDs, with: action, in: IntentHome.open())
                await IntentHome.finishFollowUp()
            } catch {
                await NagBudgetScheduler.shared.reportSaveFailure(about: payload.choreIDs)
            }
        }
    }

    /// The link to the app's own settings that iOS shows next to its notification settings.
    func userNotificationCenter(_ center: UNUserNotificationCenter, openSettingsFor notification: UNNotification?) {
        Task { @MainActor in RouteInbox.shared.open(.settings(.reminders)) }
    }

    @MainActor
    private func change(_ choreIDs: [UUID], with action: String, in context: ModelContext) throws {
        let memberID = ADHOUSEDPreferences.shared.activeMemberID
        switch action {
        case NagNotificationConstants.actionComplete:
            for id in choreIDs {
                // Can be undone on the Lock Screen, in case the thumb was faster than the thought.
                try TaskActionService.completeTask(
                    taskID: id,
                    byMemberID: memberID,
                    enableWidgetUndoWindow: true,
                    in: context
                )
            }
        case NagNotificationConstants.actionSnooze2Hours:
            for id in choreIDs {
                try TaskActionService.snoozeTask(
                    taskID: id,
                    preset: .inTwoHours,
                    reasonTag: "Later",
                    byMemberID: memberID,
                    in: context
                )
            }
        case NagNotificationConstants.actionPause1Hour:
            for id in choreIDs {
                try TaskActionService.pauseReminders(scope: .singleTask(id), durationMinutes: 60, in: context)
            }
        case NagNotificationConstants.actionAway3Hours:
            try TaskActionService.pauseReminders(scope: .entireHousehold, durationMinutes: 180, in: context)
        default:
            break
        }
    }
}
