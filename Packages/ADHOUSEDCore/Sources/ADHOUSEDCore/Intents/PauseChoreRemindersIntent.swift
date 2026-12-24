#if os(iOS)
import AppIntents
import Foundation
import SwiftData

/// "Pause my chore reminders." For a meeting, a movie, or a day that's already too full.
public struct PauseChoreRemindersIntent: ChoreActionIntentProtocol, UndoableIntent {
    public static let title: LocalizedStringResource = "Pause chore reminders"
    public static let description = IntentDescription(
        "Keeps chore reminders quiet for a while. In a shared home that goes for everyone."
    )

    public static var parameterSummary: some ParameterSummary {
        Summary("Pause chore reminders for \(\.$length)")
    }

    @Parameter(title: "How long", default: .threeHours)
    public var length: ReminderPauseLength

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = try IntentHome.open()
        let now = Date.now
        let preferences = ADHOUSEDPreferences.shared
        if let window = preferences.activeVacationBreak(at: now) {
            let back = ChorePhrase.moment(window.endDate, now: now)
            return .result(dialog: "You're on a break, so reminders are already off. They're back \(back).")
        }

        let home = try HomeRecords(in: context)
        let before = home.remindersReturn(at: now)
        // Asking twice never brings reminders back sooner.
        let end = max(length.end(from: now, in: home.household), before ?? now)
        try IntentHome.change { try pause(until: end, in: context) }

        undoManager?.registerUndo(withTarget: SharedStore.shared) { store in
            // If that can't be saved, reminders stay quiet a little longer and come back by themselves.
            let context = store.container.mainContext
            if let before, before > .now {
                try? pause(until: before, in: context)
            } else {
                try? TaskActionService.clearAwayPause(in: context)
            }
        }
        undoManager?.setActionName("Pause reminders")
        await IntentHome.finishFollowUp()

        let whose = preferences.homeLink == nil ? "Reminders are" : "Everyone's reminders are"
        return .result(dialog: "\(whose) paused. They're back \(ChorePhrase.moment(end, now: now)).")
    }

    @MainActor
    private func pause(until end: Date, in context: ModelContext) throws {
        try TaskActionService.pauseReminders(
            scope: .entireHousehold,
            durationMinutes: Int((end.timeIntervalSinceNow / 60).rounded(.up)),
            in: context
        )
    }
}

/// How long reminders can stay quiet. The app offers the same choices.
public enum ReminderPauseLength: String, AppEnum, Sendable {
    case oneHour
    case threeHours
    case restOfToday

    public static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Length of a pause")
    public static let caseDisplayRepresentations: [ReminderPauseLength: DisplayRepresentation] = [
        .oneHour: DisplayRepresentation(title: "1 hour", synonyms: ["an hour", "one hour"]),
        .threeHours: DisplayRepresentation(title: "3 hours", synonyms: ["three hours", "a few hours"]),
        .restOfToday: DisplayRepresentation(title: "the rest of today", synonyms: ["today", "the rest of the day"])
    ]

    @MainActor
    func end(from now: Date, in household: Household?) -> Date {
        switch self {
        case .oneHour: now.addingTimeInterval(3_600)
        case .threeHours: now.addingTimeInterval(3 * 3_600)
        case .restOfToday:
            VacationBreakPreset.restOfToday.suggestedRange(
                from: now,
                awakeStartMinutes: household?.awakeStartMinutes ?? Household.usualDayStart
            ).end
        }
    }
}
#endif
