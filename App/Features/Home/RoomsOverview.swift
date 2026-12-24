import ADHOUSEDCore
import SwiftUI

/// The home as a whole: how fresh it is, its rooms, and the way to everything else.
struct RoomsOverview: View {
    let home: HouseholdSnapshot
    let roomZoom: Namespace.ID
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                header
                if home.rooms.isEmpty {
                    EmptyHome()
                } else {
                    rooms
                }
                HomeLinks(home: home)
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .background { ThemedCanvas() }
        .revealsTitle(name)
        .toolbar {
            if !home.chores.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(value: HomeDestination.allChores) {
                        Label("All chores", systemImage: "list.bullet")
                    }
                }
            }
            TabToolbar(home: home)
        }
    }

    private var name: String {
        guard let name = home.household?.name, !name.isEmpty else { return "Home" }
        return name
    }

    @ViewBuilder
    private var header: some View {
        if home.rooms.isEmpty {
            ScreenHeader(name)
        } else {
            ScreenHeader(name, subtitle: HomeOutlook.sentence(freshness: home.homeFreshness, rooms: home.rooms)) {
                HomeDial(freshness: home.homeFreshness, dueCount: home.rooms.reduce(0) { $0 + $1.dueCount })
            }
        }
    }

    private var rooms: some View {
        CardGrid(home.rooms) { summary in
            NavigationLink(value: HomeDestination.room(summary.room)) {
                RoomTile(summary: summary)
            }
            .buttonStyle(.pressableRow)
            .matchedTransitionSource(id: summary.room, in: roomZoom) { $0.clipShape(theme.cardShape()) }
        }
    }
}

/// How fresh the whole home is.
private struct HomeDial: View {
    let freshness: Double
    let dueCount: Int
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        let stage = FreshnessStage(roomFreshness: freshness, dueCount: dueCount)
        ProgressRing(fraction: freshness, color: theme.ink(for: stage), lineWidth: 7)
            .overlay { ChoreGlyph(iconSymbol: "house.fill", color: theme.ink(for: stage), size: 28) }
            .frame(width: 72, height: 72)
            .animation(.snappy, value: freshness)
            .accessibilityElement()
            .accessibilityLabel(HomeOutlook.spoken(freshness: freshness))
    }
}

/// The ways to everything that isn't a room.
private struct HomeLinks: View {
    let home: HouseholdSnapshot
    @Environment(\.adhousedTheme) private var theme
    @Environment(AppSession.self) private var session

    var body: some View {
        if !home.chores.isEmpty || !home.archivedChores.isEmpty {
            SettingsCard {
                if !home.chores.isEmpty {
                    NavigationLink(value: HomeDestination.allChores) {
                        SettingsRowLayout("All chores", value: "\(home.chores.count)", icon: .symbol("list.bullet")) {
                            Image(systemName: "chevron.forward")
                                .imageScale(.small)
                                .foregroundStyle(theme.secondaryInk)
                                .accessibilityHidden(true)
                        }
                    }
                    Button {
                        session.present(.catalog)
                    } label: {
                        SettingsRowLayout("Add from the catalog", icon: .symbol("plus.square.on.square"))
                    }
                }
                if !home.archivedChores.isEmpty {
                    Button {
                        session.present(.settings(.chores))
                    } label: {
                        SettingsRowLayout(
                            "Archived chores",
                            value: "\(home.archivedChores.count)",
                            icon: .symbol("archivebox.fill")
                        )
                    }
                }
            }
            .buttonStyle(.pressableRow)
        }
    }
}

private struct EmptyHome: View {
    @Environment(AppSession.self) private var session

    var body: some View {
        EmptyStateView(
            systemImage: "house",
            title: "Your rooms show up here",
            message: "Add a chore and its room appears, with a ring that shows how fresh it is."
        ) {
            VStack(spacing: 4) {
                Button("Add a chore") { session.present(.quickAdd(text: nil)) }
                    .buttonStyle(.ad(.primary, size: .large))
                Button("Choose from the catalog") { session.present(.catalog) }
                    .buttonStyle(.ad(.quiet))
            }
        }
    }
}
