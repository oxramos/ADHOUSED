import Foundation
import SwiftData
import UserNotifications

/// Hands planned reminders to the system and takes back whatever no longer applies.
@MainActor
public final class NagBudgetScheduler {
    public static let shared = NagBudgetScheduler()

    private init() {}

    /// The notification center only exists inside an app or extension, not in unit tests.
    static var canAccessNotificationCenter: Bool {
        guard Bundle.main.bundleIdentifier != nil else { return false }
        let path = Bundle.main.bundlePath
        return path.hasSuffix(".app") || path.hasSuffix(".appex")
    }

    private var center: UNUserNotificationCenter { .current() }

    // MARK: Permission

    public func registerInteractiveCategories() {
        guard Self.canAccessNotificationCenter else { return }
        center.setNotificationCategories(ReminderCategories.all)
    }

    public func requestNotificationAuthorization() async -> Bool {
        guard Self.canAccessNotificationCenter else { return false }
        do {
            // The last option adds a link from iOS Settings to the app's own reminder settings.
            return try await center.requestAuthorization(
                options: [.alert, .sound, .badge, .providesAppNotificationSettings]
            )
        } catch {
            return false
        }
    }

    /// Adds what is new in this version to a permission given earlier. That doesn't ask the person anything.
    public func renewAuthorization() async {
        guard Self.canAccessNotificationCenter, await isAuthorized() else { return }
        _ = await requestNotificationAuthorization()
    }

    // MARK: Planned reminders

    /// Makes the scheduled reminders match the plan and returns the ones that are going to arrive. Reminders that
    /// haven't changed aren't touched.
    func schedule(
        _ slots: [PlannedNagSlot],
        showsBadge: Bool,
        now: Date,
        calendar: Calendar
    ) async -> [PlannedNagSlot] {
        guard Self.canAccessNotificationCenter else { return [] }
        // Too close to now, a reminder could be in the past by the time the system looks at it.
        let upcoming = await isAuthorized() ? slots.filter { $0.fireDate > now.addingTimeInterval(5) } : []
        let wantedIDs = Set(upcoming.map(Self.identifier))

        var scheduled: [String: String] = [:]
        for request in await center.pendingNotificationRequests()
        where request.identifier.hasPrefix(NagNotificationConstants.requestPrefix) {
            scheduled[request.identifier] = ReminderContent.fingerprint(in: request.content) ?? ""
        }
        center.removePendingNotificationRequests(withIdentifiers: scheduled.keys.filter { !wantedIDs.contains($0) })

        for slot in upcoming {
            let content = ReminderContent.content(for: slot, showsBadge: showsBadge, calendar: calendar)
            let identifier = Self.identifier(for: slot)
            guard scheduled[identifier] != ReminderContent.fingerprint(in: content) else { continue }
            let moment = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: slot.fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: moment, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
        }
        return upcoming
    }

    /// Removes reminders that are on the Lock Screen but no longer true, and all but the latest about the same chores.
    func clearDelivered(exceptAbout choreIDs: Set<UUID>) async {
        guard Self.canAccessNotificationCenter else { return }
        var seen: Set<[UUID]> = []
        let outdated = await center.deliveredNotifications()
            .filter { Self.isAboutChores($0.request.identifier) }
            .sorted { $0.date > $1.date }
            .filter { notification in
                let payload = ReminderPayload(userInfo: notification.request.content.userInfo)
                let isTrue = payload.isWeeklySummary
                    ? payload.choreIDs.contains(where: choreIDs.contains)
                    : payload.choreIDs.allSatisfy(choreIDs.contains)
                return !isTrue || !seen.insert(payload.choreIDs).inserted
            }
        center.removeDeliveredNotifications(withIdentifiers: outdated.map(\.request.identifier))

        let needless = await center.pendingNotificationRequests()
            .filter { $0.identifier.hasPrefix(NagNotificationConstants.checkInPrefix) }
            .filter { !ReminderPayload(userInfo: $0.content.userInfo).choreIDs.allSatisfy(choreIDs.contains) }
        center.removePendingNotificationRequests(withIdentifiers: needless.map(\.identifier))
    }

    /// Someone is working on a chore. Reminders about it would only get in the way, and when time is up its timer asks
    /// how it went.
    func holdBack(about work: ChoreOnTimer) async {
        guard Self.canAccessNotificationCenter else { return }
        let needless = await center.pendingNotificationRequests()
            .filter { Self.isAbout(work.choreID, $0) }
            .filter { request in
                // Check-ins have no date, but they are never more than a few minutes away.
                guard let trigger = request.trigger as? UNCalendarNotificationTrigger else { return true }
                return trigger.nextTriggerDate().map { $0 < work.end } ?? true
            }
        center.removePendingNotificationRequests(withIdentifiers: needless.map(\.identifier))

        let answered = await center.deliveredNotifications().map(\.request).filter { Self.isAbout(work.choreID, $0) }
        center.removeDeliveredNotifications(withIdentifiers: answered.map(\.identifier))
    }

    private static func isAbout(_ choreID: UUID, _ request: UNNotificationRequest) -> Bool {
        isAboutChores(request.identifier)
            && ReminderPayload(userInfo: request.content.userInfo).choreIDs == [choreID]
    }

    private static func identifier(for slot: PlannedNagSlot) -> String {
        NagNotificationConstants.requestPrefix + slot.id
    }

    private static func isAboutChores(_ identifier: String) -> Bool {
        [NagNotificationConstants.requestPrefix, NagNotificationConstants.checkInPrefix]
            .contains(where: identifier.hasPrefix)
    }

    private func isAuthorized() async -> Bool {
        switch await center.notificationSettings().authorizationStatus {
        case .denied, .notDetermined: false
        default: true
        }
    }

    // MARK: Badge

    private static let badgeKey = "adhoused.hasShownBadge"

    /// Pass `nil` when the badge is turned off.
    func showBadge(_ count: Int?) async {
        guard Self.canAccessNotificationCenter else { return }
        // An app that never shows a badge has none to clear.
        let defaults = SharedAppGroup.sharedUserDefaults
        guard count != nil || defaults.bool(forKey: Self.badgeKey) else { return }
        try? await center.setBadgeCount(count ?? 0)
        defaults.set(count != nil, forKey: Self.badgeKey)
    }

    // MARK: Single notifications

    /// Asks about a chore a while after its alarm was silenced.
    func checkIn(on choreID: UUID, choreTitle: String, afterMinutes minutes: Int) async {
        guard Self.canAccessNotificationCenter else { return }
        let content = ReminderContent.checkIn(choreID: choreID, choreTitle: choreTitle)
        let identifier = NagNotificationConstants.checkInPrefix + choreID.uuidString
        try? await send(content, identifier: identifier, after: Double(minutes) * 60)
    }

    /// For actions on notifications, where there is no screen to say that something went wrong.
    public func reportSaveFailure(about choreIDs: [UUID]) async {
        guard Self.canAccessNotificationCenter else { return }
        let content = ReminderContent.saveFailure(about: choreIDs)
        try? await send(content, identifier: NagNotificationConstants.saveFailureIdentifier, after: 1)
    }

    /// Sends the next planned reminder in a few seconds, exactly as it is going to look. Its buttons don't change
    /// anything.
    public func sendTestReminder() async throws {
        guard Self.canAccessNotificationCenter else { return }
        let context = SharedStore.shared.container.mainContext
        let home = try HomeForReminders(in: context, now: .now, calendar: .current)
        let next = home.reminders(alarmsCanRing: true).first { !$0.isWeeklyDigestSummary }
        let content = ReminderContent.content(for: next ?? .sample, showsBadge: false)
        content.userInfo = ReminderPayload(choreIDs: next?.choreIDs ?? [], isTest: true).userInfo
        try await send(content, identifier: NagNotificationConstants.testIdentifier, after: 5)
    }

    private func send(_ content: UNNotificationContent, identifier: String, after seconds: TimeInterval) async throws {
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        try await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }
}

private extension PlannedNagSlot {
    /// For a test in a home that has nothing to be reminded of.
    static var sample: PlannedNagSlot {
        PlannedNagSlot(
            taskID: UUID(),
            taskTitle: "Take out the trash",
            roomTitle: RoomCategory.entryAndTrash.title,
            fireDate: .now,
            sequenceIndex: 1,
            nagIntervalMinutes: 60,
            estimatedMinutes: 3,
            intensityTier: .gentlePings
        )
    }
}
