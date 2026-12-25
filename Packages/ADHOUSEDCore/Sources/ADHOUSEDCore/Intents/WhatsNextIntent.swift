#if os(iOS)
import AppIntents

/// "What's next?" Answers with one chore, how long it takes and how to start.
public struct WhatsNextIntent: AppIntent {
    public static let title: LocalizedStringResource = "What's next"
    public static let description = IntentDescription(
        "Tells you the next chore, how long it takes and how to start.",
        resultValueName: "Next chore"
    )

    public init() {}

    @MainActor
    public func perform() async throws
        -> some IntentResult & ReturnsValue<ChoreEntity?> & ProvidesDialog & ShowsSnippetIntent {
        let nextUp = try NextUp.current()
        return .result(
            value: nextUp.chore,
            dialog: IntentDialog(full: "\(nextUp.spoken)", supporting: "\(nextUp.summary)"),
            snippetIntent: NextUpSnippetIntent()
        )
    }
}
#endif
