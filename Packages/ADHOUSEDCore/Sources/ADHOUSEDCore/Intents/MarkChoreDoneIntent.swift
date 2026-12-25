#if os(iOS)
import AppIntents
import Foundation

/// "Mark the dishwasher done." Checks off a chore and says what is left.
public struct MarkChoreDoneIntent: ChoreActionIntentProtocol, UndoableIntent {
    public static let title: LocalizedStringResource = "Mark a chore done"
    public static let description = IntentDescription("Checks off a chore and tells you what is left for today.")

    public static var parameterSummary: some ParameterSummary {
        Summary("Mark \(\.$chore) done")
    }

    @Parameter(title: "Chore", requestValueDialog: "Which chore did you finish?")
    public var chore: ChoreEntity

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetIntent {
        let context = try IntentHome.open()
        let task = try IntentHome.chore(chore.id, in: context)
        let (choreID, choreTitle) = (task.id, task.title)
        let completion = try IntentHome.change {
            try TaskActionService.completeTask(
                taskID: choreID,
                byMemberID: ADHOUSEDPreferences.shared.activeMemberID,
                enableWidgetUndoWindow: false,
                in: context
            )
        }

        let completionID = completion?.id
        undoManager?.registerUndo(withTarget: SharedStore.shared) { store in
            // If this can't be saved, the chore still shows as done, and it can be taken back in the app.
            _ = try? TaskActionService.undoLastCompletion(
                taskID: choreID,
                explicitCompletionID: completionID,
                in: store.container.mainContext
            )
        }
        undoManager?.setActionName("Mark done")
        await IntentHome.finishFollowUp()

        let rest = try NextUp.current().rest
        return .result(
            // The snippet already says that it's done.
            dialog: IntentDialog(full: "\(choreTitle) is done. \(rest)", supporting: "\(rest)"),
            snippetIntent: NextUpSnippetIntent()
        )
    }
}
#endif
