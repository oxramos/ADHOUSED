import ADHOUSEDCore
import SwiftUI

/// The name with its icon, and the room. For most new chores this is all there is to do.
struct EditorNameSection: View {
    @Binding var draft: ChoreDraft
    @Binding var hasOwnRoom: Bool
    var focus: FocusState<ChoreEditorField?>.Binding
    let pickIcon: () -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            RowOrColumn(alignment: .top, spacing: 12, columnSpacing: 12) {
                iconButton
                WrappingField("Name", text: $draft.title, prompt: "Water the plants") { focus.wrappedValue = nil }
                    .themeFont(.sectionTitle, in: theme)
                    .submitLabel(.done)
                    .focused(focus, equals: .name)
                    .adhousedInputField()
            }
            ChoiceFlow {
                ForEach(RoomCategory.allCases) { room in
                    ChoiceChip(
                        room.title,
                        systemImage: room.symbolName,
                        isChosen: draft.room == room,
                        tint: theme.roomInk(for: room)
                    ) {
                        hasOwnRoom = true
                        draft.room = room
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Room")
        }
    }

    private var iconButton: some View {
        Button(action: pickIcon) {
            ChoreIconBadgeView(iconSymbol: draft.iconSymbol, tint: theme.roomInk(for: draft.room), size: 52)
                .overlay(alignment: .bottomTrailing) { EditMark().offset(x: 4, y: 4) }
        }
        .buttonStyle(.pressableRow)
        .accessibilityLabel("Change the icon")
    }
}
