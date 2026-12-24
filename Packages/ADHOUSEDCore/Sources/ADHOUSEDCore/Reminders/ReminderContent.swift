import Foundation
import UserNotifications

/// Builds the notifications for reminders.
enum ReminderContent {
    static func content(
        for slot: PlannedNagSlot,
        showsBadge: Bool,
        calendar: Calendar = .current
    ) -> UNMutableNotificationContent {
        let isGentle = slot.isWeeklyDigestSummary || slot.intensityTier == .gentlePings
        let content = content(
            NotificationCopy.reminder(for: slot, calendar: calendar),
            about: ReminderPayload(choreIDs: slot.choreIDs, isWeeklySummary: slot.isWeeklyDigestSummary)
        )
        content.badge = showsBadge ? NSNumber(value: slot.dueCount) : nil
        content.interruptionLevel = isGentle ? .active : .timeSensitive
        content.relevanceScore = relevance(of: slot)
        content.filterCriteria = isGentle
            ? NagNotificationConstants.gentleFilter
            : NagNotificationConstants.importantFilter
        if slot.isWeeklyDigestSummary {
            content.threadIdentifier = "weekly-summary"
        } else if slot.isGroup {
            content.categoryIdentifier = NagNotificationConstants.groupCategoryIdentifier
            content.threadIdentifier = "several-chores"
        } else {
            content.categoryIdentifier = NagNotificationConstants.categoryIdentifier
            content.threadIdentifier = slot.taskID.uuidString
        }
        content.userInfo[fingerprintKey] = fingerprint(of: content)
        return content
    }

    /// Asks about a chore a while after its alarm was silenced.
    static func checkIn(choreID: UUID, choreTitle: String) -> UNMutableNotificationContent {
        let content = content(NotificationCopy.checkIn(on: choreTitle), about: ReminderPayload(choreIDs: [choreID]))
        content.interruptionLevel = .timeSensitive
        content.relevanceScore = 1
        content.filterCriteria = NagNotificationConstants.importantFilter
        content.categoryIdentifier = NagNotificationConstants.categoryIdentifier
        content.threadIdentifier = choreID.uuidString
        return content
    }

    /// Announces the end of a chore's timer.
    static func timeIsUp(choreID: UUID, choreTitle: String) -> UNMutableNotificationContent {
        let content = content(NotificationCopy.timeIsUp(on: choreTitle), about: ReminderPayload(choreIDs: [choreID]))
        content.interruptionLevel = .timeSensitive
        content.relevanceScore = 1
        content.filterCriteria = NagNotificationConstants.timerFilter
        content.categoryIdentifier = NagNotificationConstants.timerCategoryIdentifier
        content.threadIdentifier = NagNotificationConstants.timerCategoryIdentifier
        return content
    }

    /// Says after an action on a notification that nothing was changed.
    static func saveFailure(about choreIDs: [UUID]) -> UNMutableNotificationContent {
        let content = content(NotificationCopy.saveFailure, about: ReminderPayload(choreIDs: choreIDs))
        content.filterCriteria = NagNotificationConstants.importantFilter
        return content
    }

    private static func content(
        _ copy: NotificationCopy.Copy,
        about payload: ReminderPayload
    ) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = copy.title
        content.body = copy.body
        content.sound = .default
        content.userInfo = payload.userInfo
        return content
    }

    // MARK: Telling two versions of a reminder apart

    private static let fingerprintKey = "fingerprint"

    /// Everything a person could notice about a reminder. A reminder that is scheduled already and has the same
    /// fingerprint can stay as it is.
    static func fingerprint(in content: UNNotificationContent) -> String? {
        content.userInfo[fingerprintKey] as? String
    }

    private static func fingerprint(of content: UNNotificationContent) -> String {
        [
            content.title,
            content.body,
            content.badge?.stringValue ?? "",
            content.categoryIdentifier,
            content.threadIdentifier,
            String(content.interruptionLevel.rawValue)
        ].joined(separator: "\n")
    }

    private static func relevance(of slot: PlannedNagSlot) -> Double {
        if slot.isWeeklyDigestSummary { return 0.2 }
        return switch slot.intensityTier {
        case .gentlePings: 0.5
        case .stickyLiveActivity: 0.8
        case .cutoffSystemAlarm: 1
        }
    }
}
