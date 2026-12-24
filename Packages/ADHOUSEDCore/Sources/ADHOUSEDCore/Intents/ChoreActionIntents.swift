import AppIntents
import Foundation

// Buttons in widgets, Live Activities, alarms and snippets. They take plain identifiers and stay out of the Shortcuts
// app, which has intents of its own that talk to people.

public struct CompleteTaskIntent: ChoreActionIntentProtocol {
    public static let title: LocalizedStringResource = "Mark chore done"
    public static let isDiscoverable = false

    @Parameter(title: "Chore")
    public var taskIDString: String

    /// Leaves the chore in place with an Undo button for a few seconds.
    @Parameter(title: "Offer undo", default: true)
    public var fromWidgetUndoable: Bool

    public init() {}

    public init(taskIDString: String, fromWidgetUndoable: Bool = true) {
        self.taskIDString = taskIDString
        self.fromWidgetUndoable = fromWidgetUndoable
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        let context = try IntentHome.open()
        let chore = try IntentHome.chore(taskIDString, in: context)
        // A double tap on a widget button that hasn't redrawn yet isn't a second completion.
        guard !chore.hasActiveUndoGraceWindow() else { return .result() }
        _ = try TaskActionService.completeTask(
            taskID: chore.id,
            byMemberID: ADHOUSEDPreferences.shared.activeMemberID,
            enableWidgetUndoWindow: fromWidgetUndoable,
            in: context
        )
        await IntentHome.finishFollowUp()
        return .result()
    }
}

public struct UndoCompleteTaskIntent: ChoreActionIntentProtocol {
    public static let title: LocalizedStringResource = "Undo done"
    public static let isDiscoverable = false

    @Parameter(title: "Chore")
    public var taskIDString: String

    public init() {}

    public init(taskIDString: String) {
        self.taskIDString = taskIDString
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        let context = try IntentHome.open()
        let chore = try IntentHome.chore(taskIDString, in: context)
        _ = try TaskActionService.undoLastCompletion(taskID: chore.id, in: context)
        await IntentHome.finishFollowUp()
        return .result()
    }
}

/// Takes back adding a chore, for as long as Siri shows it.
public struct UndoAddChoreIntent: ChoreActionIntentProtocol {
    public static let title: LocalizedStringResource = "Undo adding a chore"
    public static let isDiscoverable = false

    @Parameter(title: "Chore")
    public var taskIDString: String

    public init() {}

    public init(taskIDString: String) {
        self.taskIDString = taskIDString
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        let context = try IntentHome.open()
        let chore = try IntentHome.chore(taskIDString, in: context)
        try TaskActionService.deleteChore(taskID: chore.id, in: context)
        await IntentHome.finishFollowUp()
        return .result()
    }
}

/// "Later": the chore steps aside for two hours and then comes back.
public struct SnoozeChoreIntent: ChoreActionIntentProtocol {
    public static let title: LocalizedStringResource = "Do chore later"
    public static let isDiscoverable = false

    @Parameter(title: "Chore")
    public var taskIDString: String

    public init() {}

    public init(taskIDString: String) {
        self.taskIDString = taskIDString
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        let context = try IntentHome.open()
        let chore = try IntentHome.chore(taskIDString, in: context)
        try TaskActionService.snoozeTask(taskID: chore.id, preset: .inTwoHours, reasonTag: "Later", in: context)
        await IntentHome.finishFollowUp()
        return .result()
    }
}

/// Pauses reminders for one chore, or for the whole home when no chore is given.
public struct PauseTaskRemindersIntent: ChoreActionIntentProtocol {
    public static let title: LocalizedStringResource = "Pause chore reminders"
    public static let isDiscoverable = false

    @Parameter(title: "Chore")
    public var taskIDString: String

    @Parameter(title: "Minutes", default: 60)
    public var pauseMinutes: Int

    public init() {}

    public init(taskIDString: String, pauseMinutes: Int = 60) {
        self.taskIDString = taskIDString
        self.pauseMinutes = pauseMinutes
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        let context = try IntentHome.open()
        let scope: PauseScope = UUID(uuidString: taskIDString).map(PauseScope.singleTask) ?? .entireHousehold
        try TaskActionService.pauseReminders(scope: scope, durationMinutes: pauseMinutes, in: context)
        await IntentHome.finishFollowUp()
        return .result()
    }
}

/// Ends a pause or break early.
public struct ResumeRemindersIntent: ChoreActionIntentProtocol {
    public static let title: LocalizedStringResource = "Resume reminders"
    public static let isDiscoverable = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        let context = try IntentHome.open()
        try TaskActionService.clearAwayPause(in: context)
        await IntentHome.finishFollowUp()
        return .result()
    }
}

/// Takes a "whenever I can" chore, or gives it back.
public struct ClaimTaskIntent: ChoreActionIntentProtocol {
    public static let title: LocalizedStringResource = "Take chore"
    public static let isDiscoverable = false

    @Parameter(title: "Chore")
    public var taskIDString: String

    public init() {}

    public init(taskIDString: String) {
        self.taskIDString = taskIDString
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        let context = try IntentHome.open()
        let chore = try IntentHome.chore(taskIDString, in: context)
        _ = try TaskActionService.toggleTaskClaim(
            taskID: chore.id,
            byMemberID: ADHOUSEDPreferences.shared.activeMemberID,
            in: context
        )
        await IntentHome.finishFollowUp()
        return .result()
    }
}
