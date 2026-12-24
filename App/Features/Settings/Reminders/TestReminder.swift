import UserNotifications

/// A reminder a few seconds from now, so people can see and hear what to expect.
enum TestReminder {
    static func send() async throws {
        let content = UNMutableNotificationContent()
        content.title = "This is a test reminder"
        content.body = "The real ones look and sound like this."
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        // It isn't about a chore, so it has no category: its buttons would have nothing to act on.
        let request = UNNotificationRequest(
            identifier: "adhoused.test",
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        )
        try await UNUserNotificationCenter.current().add(request)
    }
}
