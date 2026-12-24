import ADHOUSEDCore
import UIKit

/// Something iOS does that keeps reminders from getting through: what it means and what to do about it.
enum ReminderObstacle: Identifiable {
    case notificationsNotAsked
    case notificationsOff
    case heldForSummary
    case hiddenByFocus
    case alarmsNotAsked
    case alarmsOff
    case liveActivitiesOff

    enum Fix {
        case askForNotifications, askForAlarms, openNotificationSettings, openAppSettings
    }

    var id: Self { self }

    var title: String {
        switch self {
        case .notificationsNotAsked: "Reminders aren't turned on yet"
        case .notificationsOff: "Reminders can't reach you"
        case .heldForSummary: "Gentle reminders arrive late"
        case .hiddenByFocus: "A Focus can hide important reminders"
        case .alarmsNotAsked: "Alarms need your permission"
        case .alarmsOff: "Alarms can't ring"
        case .liveActivitiesOff: "Chores can't stay on your Lock Screen"
        }
    }

    var message: String {
        switch self {
        case .notificationsNotAsked:
            "Nothing can remind you until you allow notifications."
        case .notificationsOff:
            "Notifications for ADHOUSED are turned off in iOS Settings."
        case .heldForSummary:
            "iOS saves them for your scheduled summary. Choose immediate delivery to get them on time."
        case .hiddenByFocus:
            "Allow time-sensitive notifications, so Sticky and Alarm chores still get through."
        case .alarmsNotAsked:
            "Chores with the Alarm style can't ring without it."
        case .alarmsOff:
            "Alarms for ADHOUSED are turned off in iOS Settings."
        case .liveActivitiesOff:
            "Live Activities for ADHOUSED are turned off in iOS Settings."
        }
    }

    var systemImage: String {
        switch self {
        case .notificationsNotAsked, .notificationsOff: "bell.slash.fill"
        case .heldForSummary: "clock.badge.fill"
        case .hiddenByFocus: "moon.fill"
        case .alarmsNotAsked, .alarmsOff: "alarm.fill"
        case .liveActivitiesOff: "platter.filled.top.iphone"
        }
    }

    var fix: Fix {
        switch self {
        case .notificationsNotAsked: .askForNotifications
        case .alarmsNotAsked: .askForAlarms
        case .notificationsOff, .heldForSummary, .hiddenByFocus: .openNotificationSettings
        case .alarmsOff, .liveActivitiesOff: .openAppSettings
        }
    }
}

extension ReminderObstacle.Fix {
    var buttonTitle: String {
        switch self {
        case .askForNotifications: "Turn on reminders"
        case .askForAlarms: "Allow alarms"
        case .openNotificationSettings, .openAppSettings: "Open iOS Settings"
        }
    }

    /// The page in iOS Settings where it can be put right, or `nil` when the app can ask for it here.
    @MainActor
    var settingsURL: URL? {
        switch self {
        case .askForNotifications, .askForAlarms: nil
        case .openNotificationSettings: URL(string: UIApplication.openNotificationSettingsURLString)
        case .openAppSettings: URL(string: UIApplication.openSettingsURLString)
        }
    }
}

extension PermissionStatus {
    /// What stands in the way, most important first. Alarms, Focus and Live Activities only matter when something
    /// uses them, so nobody is asked for permission they have no use for.
    func obstacles(for styles: Set<ReminderIntensityTier>, liveActivity: LiveActivityMode) -> [ReminderObstacle] {
        var found: [ReminderObstacle] = []
        switch notifications {
        case nil: return []
        case .notAsked: found.append(.notificationsNotAsked)
        case .denied: found.append(.notificationsOff)
        case .allowed:
            if waitsForSummary { found.append(.heldForSummary) }
            if !allowsTimeSensitive, !styles.isDisjoint(with: [.stickyLiveActivity, .cutoffSystemAlarm]) {
                found.append(.hiddenByFocus)
            }
        }
        if styles.contains(.cutoffSystemAlarm) {
            switch alarms {
            case .notAsked: found.append(.alarmsNotAsked)
            case .denied: found.append(.alarmsOff)
            case .allowed, nil: break
            }
        }
        if liveActivity != .off, !allowsLiveActivities {
            found.append(.liveActivitiesOff)
        }
        return found
    }
}
