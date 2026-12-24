#if os(iOS)
import AppIntents
import Foundation

/// "Start a timer for the dishwasher." A few minutes are enough to get going, and the rest often follows by itself.
public struct StartChoreTimerIntent: ChoreActionIntentProtocol {
    public static let title: LocalizedStringResource = "Start a chore timer"
    public static let description = IntentDescription(
        "Starts a timer for a chore, or for whatever is up next. It shows on the Lock Screen and in the Dynamic Island."
    )

    public static var parameterSummary: some ParameterSummary {
        Summary("Start a timer for \(\.$chore)") {
            \.$minutes
        }
    }

    @Parameter(title: "Chore", description: "Leave this empty to start with whatever is up next.")
    public var chore: ChoreEntity?

    @Parameter(
        title: "Minutes",
        description: "Leave this empty for your usual length.",
        inclusiveRange: (lowerBound: 1, upperBound: 180)
    )
    public var minutes: Int?

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetIntent {
        let context = try IntentHome.open()
        let timer = FocusTimerController.shared
        let wanted = try chore.map { try IntentHome.chore($0.id, in: context) }

        if let running = timer.session, goesOn(running, for: wanted) {
            if running.isPaused { await timer.togglePause().value }
        } else {
            await timer.start(try wanted ?? IntentHome.upNext(in: context), minutes: minutes).value
        }
        IntentHome.reloadControls()

        let nextUp = try NextUp.current()
        return .result(
            dialog: IntentDialog(full: "\(nextUp.spoken)", supporting: "\(nextUp.summary)"),
            snippetIntent: NextUpSnippetIntent()
        )
    }

    /// Starting over would throw away the time someone has already put in.
    @MainActor
    private func goesOn(_ running: FocusTimerSession, for wanted: ChoreTask?) -> Bool {
        minutes == nil && !running.isTimeUp() && (wanted == nil || wanted?.id == running.taskID)
    }
}
#endif
