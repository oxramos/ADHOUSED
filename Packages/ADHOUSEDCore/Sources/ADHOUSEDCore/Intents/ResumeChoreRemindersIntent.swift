#if os(iOS)
import AppIntents
import Foundation

/// "Resume my chore reminders." Can end a break too, but asks first.
public struct ResumeChoreRemindersIntent: ChoreActionIntentProtocol {
    public static let title: LocalizedStringResource = "Resume chore reminders"
    public static let description = IntentDescription(
        "Turns chore reminders back on before a pause or a break is over."
    )

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = try IntentHome.open()
        let now = Date.now
        if let window = ADHOUSEDPreferences.shared.activeVacationBreak(at: now) {
            let back = ChorePhrase.moment(window.endDate, now: now)
            try await requestConfirmation(
                actionName: .custom(
                    acceptLabel: "End the break",
                    acceptAlternatives: ["End break", "End it"],
                    denyLabel: "Keep it",
                    denyAlternatives: ["Keep the break"],
                    destructive: false
                ),
                dialog: "You're on a break, and chores are back \(back). End the break now?"
            )
        } else if try HomeRecords(in: context).remindersReturn(at: now) == nil {
            return .result(dialog: "Reminders are already on.")
        }

        try IntentHome.change { try TaskActionService.clearAwayPause(in: context) }
        await IntentHome.finishFollowUp()
        return .result(dialog: "Reminders are back on.")
    }
}
#endif
