import ADHOUSEDCore
import SwiftUI

/// What the catalog shows.
enum CatalogFilter: Hashable {
    case all
    /// The person's own templates.
    case yours
    case room(RoomCategory)

    static let choices = [CatalogFilter.all, .yours] + RoomCategory.allCases.map(CatalogFilter.room)
}

/// One line of chips that scrolls sideways.
struct CatalogFilterBar: View {
    @Binding var filter: CatalogFilter
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(CatalogFilter.choices, id: \.self) { choice in
                    Button {
                        HapticsEngine.shared.playMechanicalTap()
                        withAnimation(.snappy) { filter = choice }
                    } label: {
                        chip(for: choice)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 4)
        }
    }

    private func chip(for choice: CatalogFilter) -> Chip {
        let isSelected = choice == filter
        return switch choice {
        case .all: Chip("All", isSelected: isSelected)
        case .yours: Chip("Yours", systemImage: "bookmark.fill", isSelected: isSelected)
        case .room(let room):
            Chip(room.title, systemImage: room.symbolName, isSelected: isSelected, tint: theme.roomInk(for: room))
        }
    }
}
