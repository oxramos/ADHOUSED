import AppIntents
import Foundation

/// Opens a chore in the app. Spotlight uses it too, when someone taps a chore in the results.
public struct OpenChoreIntent: OpenIntent {
    public static let title: LocalizedStringResource = "Open a chore"
    public static let description = IntentDescription("Opens a chore in ADHOUSED.")

    public static var parameterSummary: some ParameterSummary {
        Summary("Open \(\.$target)")
    }

    @Parameter(title: "Chore", requestValueDialog: "Which chore?")
    public var target: ChoreEntity

    public init() {}

    public init(_ chore: ChoreEntity) {
        target = chore
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: target.id) else { throw ChoreIntentError.choreNotFound }
        RouteInbox.shared.open(.chore(id))
        return .result()
    }
}
