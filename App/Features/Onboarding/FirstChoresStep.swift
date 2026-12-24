import ADHOUSEDCore
import SwiftUI

/// Rooms first, then a few suggestions for each. The recommended ones are already picked, so going on is a good answer.
struct FirstChoresStep: View {
    @Binding var rooms: Set<RoomCategory>
    @Binding var selection: CatalogSelection
    let onContinue: () -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        let count = selection.chosen(from: StarterCatalog.allTemplates).count

        OnboardingPage(
            step: .chores,
            title: "Pick a few chores",
            message: "A small start is a good one. You can add and change everything later.",
            main: OnboardingAction(title: "Continue", isEnabled: count > 0, perform: onContinue),
            status: total(count)
        ) {
            SettingsSection("Your rooms") { roomChips }
            ForEach(RoomCategory.allCases.filter(rooms.contains)) { room in
                RoomSuggestions(room: room, selection: $selection)
                    .transition(.opacity)
            }
        }
        .animation(.snappy, value: count)
    }

    private var roomChips: some View {
        ChoiceFlow {
            ForEach(RoomCategory.allCases) { room in
                ChoiceChip(
                    room.title,
                    systemImage: room.symbolName,
                    isChosen: rooms.contains(room),
                    tint: theme.roomInk(for: room)
                ) {
                    toggle(room)
                }
            }
        }
    }

    private func toggle(_ room: RoomCategory) {
        if rooms.remove(room) == nil {
            rooms.insert(room)
            selection.pick(room.recommendedChores)
        } else {
            selection.drop(StarterCatalog.allTemplates.filter { $0.room == room })
        }
    }

    private func total(_ count: Int) -> String {
        switch count {
        case 0: "Pick at least one to start with"
        case 1...2: "\(ChorePhrase.chores(count)) to start with"
        default: "\(ChorePhrase.chores(count)), never more than 2 on the first day"
        }
    }
}

/// A room's most useful chores, and the rest of them on request.
private struct RoomSuggestions: View {
    let room: RoomCategory
    @Binding var selection: CatalogSelection
    @State private var showsAll = false

    private static let firstLook = 3

    var body: some View {
        // The catalog starts each room with the recommended ones.
        let chores = StarterCatalog.allTemplates.filter { $0.room == room }
        let hidden = chores.count - Self.firstLook

        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(room.title)
            ForEach(showsAll ? chores : Array(chores.prefix(Self.firstLook))) { chore in
                CatalogRow(
                    template: chore,
                    isPicked: selection.contains(chore),
                    weekdays: $selection[weekdaysFor: chore]
                ) {
                    HapticsEngine.shared.playMechanicalTap()
                    withAnimation(.snappy) { selection.toggle(chore) }
                }
            }
            if !showsAll, hidden > 0 {
                Button("Show \(hidden) more") {
                    withAnimation(.snappy) { showsAll = true }
                }
                .buttonStyle(.ad(.quiet, expands: true))
                .accessibilityLabel("Show \(hidden) more for \(room.title)")
            }
        }
        // Coming back to picks that would be hidden shows the whole room.
        .onAppear {
            if chores.dropFirst(Self.firstLook).contains(where: selection.contains) { showsAll = true }
        }
    }
}
