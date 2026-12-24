import AppIntents
import Foundation

// Timer buttons for widgets, Live Activities, notifications and snippets. They work without opening the app.

/// Starts a timer for a chore and puts it on the Lock Screen and in the Dynamic Island.
public struct StartTimerIntent: ChoreActionIntentProtocol {
    public static let title: LocalizedStringResource = "Start chore timer"
    public static let isDiscoverable = false

    @Parameter(title: "Chore")
    public var taskIDString: String

    /// Zero uses the person's usual length.
    @Parameter(title: "Minutes", default: 0)
    public var minutes: Int

    public init() {}

    public init(taskIDString: String, minutes: Int = 0) {
        self.taskIDString = taskIDString
        self.minutes = minutes
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        let context = try IntentHome.open()
        let chore = try IntentHome.chore(taskIDString, in: context)
        await FocusTimerController.shared.start(chore, minutes: minutes > 0 ? minutes : nil).value
        IntentHome.reloadControls()
        return .result()
    }
}

/// Pauses the running timer, or resumes a paused one.
public struct ToggleTimerIntent: ChoreActionIntentProtocol {
    public static let title: LocalizedStringResource = "Pause or resume timer"
    public static let isDiscoverable = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        FocusTimerController.shared.reload()
        await FocusTimerController.shared.togglePause().value
        return .result()
    }
}

public struct ExtendTimerIntent: ChoreActionIntentProtocol {
    public static let title: LocalizedStringResource = "Add time to timer"
    public static let isDiscoverable = false

    @Parameter(title: "Minutes", default: 5)
    public var minutes: Int

    public init() {}

    public init(minutes: Int) {
        self.minutes = minutes
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        FocusTimerController.shared.reload()
        await FocusTimerController.shared.extend(byMinutes: minutes).value
        return .result()
    }
}

public struct StopTimerIntent: ChoreActionIntentProtocol {
    public static let title: LocalizedStringResource = "Stop timer"
    public static let isDiscoverable = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        FocusTimerController.shared.reload()
        await FocusTimerController.shared.cancel().value
        IntentHome.reloadControls()
        return .result()
    }
}
