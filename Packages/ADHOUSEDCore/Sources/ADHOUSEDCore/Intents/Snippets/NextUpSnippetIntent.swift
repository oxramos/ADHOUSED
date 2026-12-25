#if os(iOS)
import AppIntents

/// Draws the card under Siri's answers about what's next. The system runs this again after every tap on one of its
/// buttons, so it always shows how things are now.
public struct NextUpSnippetIntent: SnippetIntent {
    public static let title: LocalizedStringResource = "Show what's next"
    public static let isDiscoverable = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ShowsSnippetView {
        .result(view: NextUpSnippet(nextUp: try NextUp.current(), look: .current))
    }
}
#endif
