#if os(iOS)
import AppIntents
import Foundation

/// Which chore reminders may get through while a Focus is on. People set this up with the Focus in iOS Settings, and
/// the system compares every notification's `filterCriteria` with the predicate from here.
public struct ChoreRemindersFocusFilter: SetFocusFilterIntent {
    public static let title: LocalizedStringResource = "Chore reminders"
    public static let description = IntentDescription(
        "Choose which chore reminders may get through while this Focus is on."
    )

    @Parameter(title: "Let through", default: .all)
    public var reminders: FocusReminders

    public init() {}

    public static func suggestedFocusFilters(
        for context: FocusFilterSuggestionContext
    ) async -> [ChoreRemindersFocusFilter] {
        let filter = ChoreRemindersFocusFilter()
        filter.reminders = .important
        return [filter]
    }

    public var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "Chore reminders",
            subtitle: FocusReminders.caseDisplayRepresentations[reminders]?.title
        )
    }

    public var appContext: FocusFilterAppContext {
        FocusFilterAppContext(notificationFilterPredicate: reminders.predicate)
    }

    /// Nothing in the app itself looks different during a Focus.
    public func perform() async throws -> some IntentResult {
        .result()
    }
}

public enum FocusReminders: String, AppEnum, Sendable {
    case all
    case important
    case nothing

    public static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Reminders")
    public static let caseDisplayRepresentations: [FocusReminders: DisplayRepresentation] = [
        .all: "All reminders",
        .important: DisplayRepresentation(title: "Only important ones", subtitle: "From Sticky and Alarm chores"),
        .nothing: DisplayRepresentation(title: "No reminders", subtitle: "Alarms still ring")
    ]

    var predicate: NSPredicate {
        let kinds: [String]
        switch self {
        case .all: return NSPredicate(value: true)
        case .important: kinds = [NagNotificationConstants.importantFilter]
        case .nothing: kinds = []
        }
        // Someone started the timer a moment ago and waits for its end, so that always gets through.
        return NSPredicate(format: "SELF IN %@", argumentArray: [kinds + [NagNotificationConstants.timerFilter]])
    }
}
#endif
