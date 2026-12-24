import Observation

/// Where to go next, left by a notification, an App Intent, a control or a link for the app to pick up.
/// Intents can finish before the app has a window, so the request has to wait somewhere.
@MainActor
@Observable
public final class RouteInbox {
    public static let shared = RouteInbox()

    public private(set) var pending: AppRoute?

    private init() {}

    public func open(_ route: AppRoute) {
        pending = route
    }

    public func take() -> AppRoute? {
        defer { pending = nil }
        return pending
    }
}
