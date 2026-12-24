import ADHOUSEDCore
import SwiftData
import UserNotifications

/// Carries out what someone chose on a notification: an action button, or a tap that opens the chore.
final class NotificationHandler: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        let isTimerAlert = notification.request.content.categoryIdentifier == NagNotificationConstants.timerCategoryIdentifier
        // The timer screen already says that time is up.
        if isTimerAlert, await AppSession.shared.isTimerPresented { return [.sound] }
        return [.banner, .list, .sound]
    }

    @MainActor
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let context = SharedAppGroup.sharedModelContainer.mainContext
        let content = response.notification.request.content
        let choreID = (content.userInfo["taskID"] as? String).flatMap(UUID.init(uuidString:))
        let memberID = ADHOUSEDPreferences.shared.activeMemberID

        switch response.actionIdentifier {
        case UNNotificationDefaultActionIdentifier:
            if content.categoryIdentifier == NagNotificationConstants.timerCategoryIdentifier {
                RouteInbox.shared.open(.timer)
            } else if let choreID, content.userInfo["isWeeklyDigestSummary"] as? Bool != true {
                RouteInbox.shared.open(.chore(choreID))
            } else {
                RouteInbox.shared.open(.today)
            }
        case NagNotificationConstants.actionComplete:
            if let choreID {
                _ = try? TaskActionService.completeTask(
                    taskID: choreID,
                    byMemberID: memberID,
                    enableWidgetUndoWindow: false,
                    in: context
                )
            }
        case NagNotificationConstants.actionExtendTimer:
            await FocusTimerController.shared.extend(byMinutes: 5).value
        case NagNotificationConstants.actionStart2MinTimer:
            if let choreID {
                RouteInbox.shared.open(.startTimer(choreID: choreID, minutes: nil))
            }
        case NagNotificationConstants.actionSnooze2Hours:
            if let choreID {
                try? TaskActionService.snoozeTask(
                    taskID: choreID,
                    preset: .inTwoHours,
                    reasonTag: "Notification snooze",
                    byMemberID: memberID,
                    in: context
                )
            }
        case NagNotificationConstants.actionPause1Hour:
            if let choreID {
                try? TaskActionService.pauseReminders(scope: .singleTask(choreID), durationMinutes: 60, in: context)
            }
        case NagNotificationConstants.actionAway3Hours:
            try? TaskActionService.pauseReminders(scope: .entireHousehold, durationMinutes: 180, in: context)
        default:
            break
        }
        await ReminderCoordinator.shared.reconcileAll(in: context)
    }
}
