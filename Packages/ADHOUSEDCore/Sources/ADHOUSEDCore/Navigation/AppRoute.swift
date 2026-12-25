import Foundation

/// Everywhere a widget, Live Activity, notification, Siri shortcut or link can send someone inside the app.
public enum AppRoute: Hashable, Sendable {
    case today
    case home
    case room(RoomCategory)
    case wins
    case chore(UUID)
    /// Opens quick add, optionally with text already typed.
    case addChore(text: String?)
    /// Opens the running timer.
    case timer
    /// Starts a timer for a chore, using the person's usual length when `minutes` is `nil`.
    case startTimer(choreID: UUID, minutes: Int?)
    case helpMeChoose
    case checkIn
    case breaks
    case settings(SettingsPage?)

    public static let scheme = "adhoused"

    public init?(url: URL) {
        guard url.scheme?.lowercased() == Self.scheme,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let screen = components.host?.lowercased() else {
            return nil
        }
        let firstPathPart = url.pathComponents.first { $0 != "/" }
        func query(_ name: String) -> String? {
            components.queryItems?.first { $0.name == name }?.value
        }

        switch screen {
        case "today": self = .today
        case "home": self = .home
        case "wins": self = .wins
        case "timer": self = .timer
        case "choose": self = .helpMeChoose
        case "check-in": self = .checkIn
        case "breaks": self = .breaks
        case "add": self = .addChore(text: query("text"))
        case "settings": self = .settings(firstPathPart.flatMap(SettingsPage.init(rawValue:)))
        case "room":
            guard let room = firstPathPart.flatMap(RoomCategory.init(rawValue:)) else { return nil }
            self = .room(room)
        case "chore":
            guard let id = firstPathPart.flatMap(UUID.init(uuidString:)) else { return nil }
            self = .chore(id)
        case "start":
            guard let id = firstPathPart.flatMap(UUID.init(uuidString:)) else { return nil }
            self = .startTimer(choreID: id, minutes: query("minutes").flatMap(Int.init))
        default:
            return nil
        }
    }

    public var url: URL {
        var components = URLComponents()
        components.scheme = Self.scheme
        switch self {
        case .today: components.host = "today"
        case .home: components.host = "home"
        case .wins: components.host = "wins"
        case .timer: components.host = "timer"
        case .helpMeChoose: components.host = "choose"
        case .checkIn: components.host = "check-in"
        case .breaks: components.host = "breaks"
        case .addChore(let text):
            components.host = "add"
            if let text { components.queryItems = [URLQueryItem(name: "text", value: text)] }
        case .settings(let page):
            components.host = "settings"
            if let page { components.path = "/\(page.rawValue)" }
        case .room(let room):
            components.host = "room"
            components.path = "/\(room.rawValue)"
        case .chore(let id):
            components.host = "chore"
            components.path = "/\(id.uuidString)"
        case .startTimer(let id, let minutes):
            components.host = "start"
            components.path = "/\(id.uuidString)"
            if let minutes { components.queryItems = [URLQueryItem(name: "minutes", value: String(minutes))] }
        }
        // Every case above produces a valid scheme and host.
        return components.url ?? URL(string: "\(Self.scheme)://today")!
    }
}

public enum SettingsPage: String, CaseIterable, Hashable, Sendable {
    case look
    case reminders
    case lockScreen = "lock-screen"
    case household
    case chores
    case breaks
    case about
}
