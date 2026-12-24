import AppIntents
import Foundation

/// Opens the app at one of its `adhoused://` links, for buttons outside the app that can only run an intent.
public struct OpenRouteIntent: AppIntent {
    public static let title: LocalizedStringResource = "Open ADHOUSED"
    public static let isDiscoverable = false
    #if os(iOS)
    public static let supportedModes: IntentModes = .foreground
    #endif

    @Parameter(title: "Link")
    public var link: String

    public init() {}

    public init(_ route: AppRoute) {
        link = route.url.absoluteString
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        RouteInbox.shared.open(URL(string: link).flatMap(AppRoute.init(url:)) ?? .today)
        return .result()
    }
}
