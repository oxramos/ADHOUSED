import ADHOUSEDCore
import SwiftUI

/// The Home tab: every room at a glance, and from there each room and the full list of chores.
struct HomeScreen: View {
    let home: HouseholdSnapshot
    @Environment(AppSession.self) private var session
    @Namespace private var roomZoom

    var body: some View {
        @Bindable var session = session

        NavigationStack(path: $session.homePath) {
            RoomsOverview(home: home, roomZoom: roomZoom)
                .navigationDestination(for: HomeDestination.self) { destination in
                    switch destination {
                    case .room(let room):
                        RoomScreen(room: room, home: home)
                            .modifier(ZoomFromTile(room: room, namespace: roomZoom))
                    case .allChores:
                        AllChoresScreen(home: home)
                    }
                }
        }
    }
}

/// A room opens out of its tile, or slides in like any other screen when motion is reduced.
private struct ZoomFromTile: ViewModifier {
    let room: RoomCategory
    let namespace: Namespace.ID
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content.navigationTransition(.zoom(sourceID: room, in: namespace))
        }
    }
}
