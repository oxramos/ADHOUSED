import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Links into the app")
struct AppRouteTests {
    private static let choreID = UUID()

    private static let everywhere: [AppRoute] = [
        .today, .home, .wins, .timer, .helpMeChoose, .checkIn, .breaks,
        .chore(choreID),
        .startTimer(choreID: choreID, minutes: nil),
        .startTimer(choreID: choreID, minutes: 25),
        .addChore(text: nil),
        .addChore(text: ""),
        .addChore(text: "Wash & fold = done? 50% wool + socks #2 / blue; every Friday 🧺"),
        .settings(nil)
    ] + RoomCategory.allCases.map { .room($0) } + SettingsPage.allCases.map { .settings($0) }

    @Test("Every link leads back to the place it was made for", arguments: everywhere)
    func roundTrip(route: AppRoute) {
        #expect(AppRoute(url: route.url) == route)
    }

    @Test("Links in widgets and notifications that are already out there keep working", arguments: [
        ("adhoused://today", AppRoute.today),
        ("ADHOUSED://Today", .today),
        ("adhoused://home", .home),
        ("adhoused://room/kitchen", .room(.kitchen)),
        ("adhoused://wins", .wins),
        ("adhoused://timer", .timer),
        ("adhoused://choose", .helpMeChoose),
        ("adhoused://check-in", .checkIn),
        ("adhoused://breaks", .breaks),
        ("adhoused://add", .addChore(text: nil)),
        ("adhoused://add?text=Water%20plants", .addChore(text: "Water plants")),
        ("adhoused://settings", .settings(nil)),
        ("adhoused://settings/lock-screen", .settings(.lockScreen)),
        ("adhoused://settings/something-newer", .settings(nil))
    ])
    func spelling(link: String, route: AppRoute) throws {
        #expect(AppRoute(url: try #require(URL(string: link))) == route)
    }

    @Test("A link that leads nowhere opens nothing", arguments: [
        "https://today",
        "adhoused:today",
        "adhoused://nowhere",
        "adhoused://room",
        "adhoused://room/garage",
        "adhoused://chore",
        "adhoused://chore/dishes",
        "adhoused://start/dishes?minutes=5"
    ])
    func nowhere(link: String) throws {
        #expect(AppRoute(url: try #require(URL(string: link))) == nil)
    }

    @Test("A request to go somewhere waits until it's picked up, and only once")
    @MainActor
    func inbox() {
        RouteInbox.shared.open(.wins)
        RouteInbox.shared.open(.timer)
        #expect(RouteInbox.shared.take() == .timer)
        #expect(RouteInbox.shared.take() == nil)
    }
}
