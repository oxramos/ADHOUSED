import ADHOUSEDCore
import SwiftUI

/// Every active chore of the home in one list that can be searched, sorted and narrowed down to a person.
struct AllChoresScreen: View {
    let home: HouseholdSnapshot
    @AppStorage("allChoresOrder") private var order = ChoreListing.Order.due
    @State private var person = ChoreListing.Person.everyone
    @State private var searchText = ""

    var body: some View {
        let listing = listing
        let sections = listing.sections(of: home.chores, now: home.now)
        List {
            if listing.person != .everyone {
                personFilter
            }
            if sections.isEmpty {
                NothingFound(listing: listing, home: home, showEveryone: showEveryone)
                    .themedListRow(top: 24)
            }
            ForEach(sections) { section in
                ChoreListSection(title: section.title, items: section.items, home: home, showsRoom: order != .room)
            }
        }
        .themedList()
        .scrollDismissesKeyboard(.immediately)
        .animation(.snappy, value: order)
        .animation(.snappy, value: listing.person)
        .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search chores")
        .navigationTitle("All chores")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { options }
        }
    }

    private var listing: ChoreListing {
        ChoreListing(order: order, person: isPersonHere ? person : .everyone, searchText: searchText)
    }

    /// Someone may leave the home while their chores are on screen.
    private var isPersonHere: Bool {
        guard home.isShared else { return false }
        if case .member(let id) = person { return home.member(id) != nil }
        return true
    }

    private var options: some View {
        Menu(home.isShared ? "Sort and filter" : "Sort", systemImage: "line.3.horizontal.decrease") {
            Picker("Sort by", selection: $order) {
                ForEach(ChoreListing.Order.allCases) { order in
                    Text(order.title).tag(order)
                }
            }
            .pickerStyle(.inline)
            if home.isShared {
                Picker("Whose chores", selection: $person) {
                    Text("Everyone").tag(ChoreListing.Person.everyone)
                    ForEach(home.members) { member in
                        Text(member.displayName).tag(ChoreListing.Person.member(member.id))
                    }
                    Text("Up for anyone").tag(ChoreListing.Person.anyone)
                }
                .pickerStyle(.inline)
            }
        }
    }

    private var personFilter: some View {
        let name = listing.person.name(in: home)
        return ChoiceChip(
            name,
            spokenTitle: "Showing \(name). Show everyone's chores",
            systemImage: "xmark",
            isChosen: true,
            choose: showEveryone
        )
        .themedListRow(top: 8, bottom: 0)
    }

    private func showEveryone() {
        person = .everyone
    }
}

/// Nothing matches: says so, and turns what was typed into a new chore.
private struct NothingFound: View {
    let listing: ChoreListing
    let home: HouseholdSnapshot
    let showEveryone: () -> Void
    @Environment(AppSession.self) private var session

    var body: some View {
        let isFiltered = listing.person != .everyone
        if listing.query.isEmpty {
            EmptyStateView(
                systemImage: "checklist",
                title: isFiltered ? "Nothing on this list" : "No chores yet",
                message: isFiltered ? listing.person.emptyMessage(in: home) : "Add the first one and it shows up here."
            ) {
                if isFiltered {
                    Button("Show everyone's chores", action: showEveryone)
                        .buttonStyle(.ad(.secondary))
                } else {
                    Button("Add a chore") { session.present(.quickAdd(text: nil)) }
                        .buttonStyle(.ad(.primary))
                }
            }
        } else {
            EmptyStateView(
                systemImage: "magnifyingglass",
                title: "No chore found",
                message: "Nothing in your home matches “\(listing.query)”."
            ) {
                VStack(spacing: 4) {
                    Button("Add “\(listing.query)”") { session.present(.quickAdd(text: listing.query)) }
                        .buttonStyle(.ad(.primary))
                    if isFiltered {
                        Button("Look through everyone's chores", action: showEveryone)
                            .buttonStyle(.ad(.quiet))
                    }
                }
            }
        }
    }
}

private extension ChoreListing.Person {
    func name(in home: HouseholdSnapshot) -> String {
        switch self {
        case .everyone: "Everyone"
        case .member(let id): home.member(id)?.displayName ?? "Someone who left"
        case .anyone: "Up for anyone"
        }
    }

    func emptyMessage(in home: HouseholdSnapshot) -> String {
        self == .anyone ? "Every chore belongs to someone right now." : "\(name(in: home)) has no chores right now."
    }
}
