import SwiftUI

/// Two or three rooms below each other, with their names.
struct WidgetRoomList: View {
    let rooms: [WidgetRoom]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(rooms) { room in
                WidgetRoomLink(room: room) {
                    HStack(spacing: 8) {
                        WidgetRoomDial(room: room, size: 32)
                        WidgetRoomText(room: room, nameStyle: .subheadlineStrong)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                }
            }
        }
    }
}
