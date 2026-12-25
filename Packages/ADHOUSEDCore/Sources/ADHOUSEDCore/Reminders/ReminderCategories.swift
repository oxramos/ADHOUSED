import UserNotifications

/// The buttons under each kind of notification. Two of them show when space is tight, so the most useful come first.
enum ReminderCategories {
    static var all: Set<UNNotificationCategory> { [chore, severalChores, timer] }

    private static var chore: UNNotificationCategory {
        category(NagNotificationConstants.categoryIdentifier, actions: [
            // Works on the Lock Screen without unlocking. Putting the wrong chore down as done takes one tap to undo.
            action(NagNotificationConstants.actionComplete, "Done", symbol: "checkmark"),
            action(NagNotificationConstants.actionStart2MinTimer, "Start timer", symbol: "timer", options: .foreground),
            later
        ])
    }

    private static var severalChores: UNNotificationCategory {
        category(NagNotificationConstants.groupCategoryIdentifier, actions: [
            action(
                NagNotificationConstants.actionStart2MinTimer,
                "Start the first one",
                symbol: "timer",
                options: .foreground
            ),
            later
        ])
    }

    private static var timer: UNNotificationCategory {
        category(NagNotificationConstants.timerCategoryIdentifier, actions: [
            action(NagNotificationConstants.actionComplete, "Done", symbol: "checkmark"),
            action(NagNotificationConstants.actionExtendTimer, "5 more minutes", symbol: "plus")
        ])
    }

    private static var later: UNNotificationAction {
        action(NagNotificationConstants.actionSnooze2Hours, "Remind me in 2 hours", symbol: "clock")
    }

    private static func action(
        _ identifier: String,
        _ title: String,
        symbol: String,
        options: UNNotificationActionOptions = []
    ) -> UNNotificationAction {
        UNNotificationAction(
            identifier: identifier,
            title: title,
            options: options,
            icon: UNNotificationActionIcon(systemImageName: symbol)
        )
    }

    private static func category(_ identifier: String, actions: [UNNotificationAction]) -> UNNotificationCategory {
        UNNotificationCategory(
            identifier: identifier,
            actions: actions,
            intentIdentifiers: [],
            hiddenPreviewsBodyPlaceholder: "Chore reminder",
            options: []
        )
    }
}
