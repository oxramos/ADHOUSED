import SwiftUI

/// Up to four rooms next to each other, with their names.
struct WidgetRoomColumns: View {
    let rooms: [WidgetRoom]

    var body: some View {
        // Aligned at the top, so a name that needs two lines doesn't push its ring out of line.
        HStack(alignment: .top, spacing: 6) {
            ForEach(rooms) { room in
                WidgetRoomLink(room: room) {
                    VStack(spacing: 6) {
                        WidgetRoomDial(room: room, size: 58)
                        WidgetRoomText(room: room, nameStyle: .captionStrong, alignment: .center)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .frame(maxHeight: .infinity)
    }
}
