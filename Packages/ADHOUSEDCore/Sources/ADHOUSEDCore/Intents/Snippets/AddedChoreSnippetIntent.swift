#if os(iOS)
import AppIntents
import Foundation

/// Shows the chore that Siri just added, so that a word it got wrong can be put right or taken back straight away.
public struct AddedChoreSnippetIntent: SnippetIntent {
    public static let title: LocalizedStringResource = "Show a new chore"
    public static let isDiscoverable = false

    @Parameter(title: "Chore")
    public var taskIDString: String

    /// Still known after the chore is gone.
    @Parameter(title: "Name")
    public var name: String

    public init() {}

    public init(taskIDString: String, name: String) {
        self.taskIDString = taskIDString
        self.name = name
    }

    @MainActor
    public func perform() async throws -> some IntentResult & ShowsSnippetView {
        .result(view: AddedChoreSnippet(added: try AddedChore(id: taskIDString), name: name, look: .current))
    }
}
#endif
