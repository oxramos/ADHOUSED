import SwiftUI

/// Opens a room.
struct WidgetRoomLink<Content: View>: View {
    let room: WidgetRoom
    @ViewBuilder let content: Content

    var body: some View {
        Link(destination: AppRoute.room(room.room).url) {
            content.contentShape(Rectangle())
        }
        .accessibilityLabel("\(room.room.title), \(room.spokenStatus)")
    }
}
