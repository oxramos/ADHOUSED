import AppIntents
import Foundation

/// The places in the app that Siri, Shortcuts and Control Center can open.
public enum AppScreen: String, AppEnum, Sendable {
    case today
    case upNext
    case addChore
    case helpMeChoose
    case home
    case wins
    case breaks

    public static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Screen")
    public static let caseDisplayRepresentations: [AppScreen: DisplayRepresentation] = [
        .today: DisplayRepresentation(title: "Today", image: .init(systemName: "checklist")),
        .upNext: DisplayRepresentation(title: "What's next", image: .init(systemName: "arrow.right.circle")),
        .addChore: DisplayRepresentation(title: "Add a chore", image: .init(systemName: "plus")),
        .helpMeChoose: DisplayRepresentation(title: "Help me choose", image: .init(systemName: "wand.and.stars")),
        .home: DisplayRepresentation(title: "Home", image: .init(systemName: "square.grid.2x2")),
        .wins: DisplayRepresentation(title: "Wins", image: .init(systemName: "trophy")),
        .breaks: DisplayRepresentation(title: "Breaks", image: .init(systemName: "beach.umbrella.fill"))
    ]

    @MainActor
    var route: AppRoute {
        switch self {
        case .today: .today
        case .upNext: Self.upNextRoute
        case .addChore: .addChore(text: nil)
        case .helpMeChoose: .helpMeChoose
        case .home: .home
        case .wins: .wins
        case .breaks: .breaks
        }
    }

    /// Today says why when there is no next chore, or when the chores can't be read.
    @MainActor
    private static var upNextRoute: AppRoute {
        guard let context = try? IntentHome.open(), let chore = try? IntentHome.upNext(in: context) else {
            return .today
        }
        return .chore(chore.id)
    }
}

/// Opens the app at one of its screens. Also what the controls do that open the app.
public struct OpenScreenIntent: OpenIntent {
    public static let title: LocalizedStringResource = "Open a screen"
    public static let description = IntentDescription("Opens ADHOUSED where you want to be.")

    public static var parameterSummary: some ParameterSummary {
        Summary("Open \(\.$target)")
    }

    @Parameter(title: "Screen", requestValueDialog: "Which screen?")
    public var target: AppScreen

    public init() {}

    public init(_ target: AppScreen) {
        self.target = target
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        RouteInbox.shared.open(target.route)
        return .result()
    }
}
