import ActivityKit
import AlarmKit
import Observation
import UserNotifications

/// What iOS lets the app do to reach someone. iOS doesn't announce changes, so Settings asks again whenever the
/// app comes back to the front.
@MainActor
@Observable
final class PermissionStatus {
    enum Access {
        case notAsked, denied, allowed
    }

    /// `nil` until the first look.
    private(set) var notifications: Access?
    private(set) var alarms: Access?
    private(set) var allowsTimeSensitive = true
    /// iOS collects notifications and delivers them together at set times.
    private(set) var waitsForSummary = false
    private(set) var allowsBadge = true
    private(set) var allowsLiveActivities = true

    var blocksReminders: Bool {
        notifications == .notAsked || notifications == .denied
    }

    func refresh() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notifications = Access(settings)
        allowsTimeSensitive = settings.timeSensitiveSetting != .disabled
        waitsForSummary = settings.scheduledDeliverySetting == .enabled
        allowsBadge = settings.badgeSetting != .disabled
        alarms = Access(AlarmManager.shared.authorizationState)
        allowsLiveActivities = ActivityAuthorizationInfo().areActivitiesEnabled
    }

    func requestNotifications() async {
        // A failed request looks the same as a refusal, and the refresh shows what to do next either way.
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(
            options: [.alert, .sound, .badge, .providesAppNotificationSettings]
        )
        await refresh()
    }

    func requestAlarms() async {
        _ = try? await AlarmManager.shared.requestAuthorization()
        await refresh()
    }
}

private extension PermissionStatus.Access {
    init(_ settings: UNNotificationSettings) {
        switch settings.authorizationStatus {
        case .notDetermined:
            self = .notAsked
        case .denied:
            self = .denied
        default:
            // Allowed, but switched off everywhere they could be seen, is as good as off.
            let places = [settings.alertSetting, settings.lockScreenSetting, settings.notificationCenterSetting]
            self = places.contains(.enabled) ? .allowed : .denied
        }
    }

    init(_ state: AlarmManager.AuthorizationState) {
        switch state {
        case .notDetermined: self = .notAsked
        case .denied: self = .denied
        default: self = .allowed
        }
    }
}
