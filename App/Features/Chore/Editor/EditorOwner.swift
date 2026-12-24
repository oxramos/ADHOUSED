import ADHOUSEDCore
import SwiftUI

/// Whose job the chore is, in homes with more than one person.
struct EditorOwner: View {
    @Binding var owner: ChoreDraft.Owner
    let home: HouseholdSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(AssignmentMode.allCases) { mode in
                EditorChoiceRow(
                    title: mode.title,
                    explanation: mode.subtitle,
                    systemImage: mode.symbolName,
                    isChosen: owner.mode == mode
                ) {
                    owner.mode = mode
                }
                if owner.mode == mode {
                    people(for: mode)
                        .padding(.bottom, 10)
                        .transition(.opacity)
                }
            }
        }
        .padding(.horizontal, 16)
    }

    @ViewBuilder
    private func people(for mode: AssignmentMode) -> some View {
        switch mode {
        case .anyone:
            EmptyView()
        case .assigned:
            PersonChoice(people: home.members, selection: owner.personID) { owner.personID = $0 }
        case .alternating:
            if home.members.count > 2 {
                TurnOrder(owner: $owner, home: home)
            } else {
                NextPerson(owner: $owner, home: home)
            }
        }
    }
}

private struct PersonChoice: View {
    let people: [HouseholdMember]
    let selection: UUID?
    let choose: (UUID) -> Void

    var body: some View {
        ChoiceFlow {
            ForEach(people) { person in
                ChoiceChip(
                    "\(person.emoji) \(person.displayName)",
                    spokenTitle: person.displayName,
                    isChosen: person.id == selection
                ) {
                    choose(person.id)
                }
            }
        }
    }
}

/// With two people the order is clear, and all that's left to say is who starts.
private struct NextPerson: View {
    @Binding var owner: ChoreDraft.Owner
    let home: HouseholdSnapshot
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Whose turn it is next")
                .themeFont(.captionStrong, in: theme)
                .foregroundStyle(theme.secondaryInk)
                .accessibilityAddTraits(.isHeader)
            PersonChoice(people: home.members, selection: owner.turnOrder.first) { owner.startTurns(with: $0) }
        }
    }
}

/// Everyone who takes turns, one below the other. Whoever is on top is next.
private struct TurnOrder: View {
    @Binding var owner: ChoreDraft.Owner
    let home: HouseholdSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(owner.turnOrder.compactMap(home.member)) { person in
                TurnRow(person: person, isNext: person.id == owner.turnOrder.first) {
                    options(for: person)
                }
            }
            ChoiceFlow {
                ForEach(home.members.filter { !owner.turnOrder.contains($0.id) }) { person in
                    ChoiceChip("Add \(person.displayName)", systemImage: "plus", isChosen: false) {
                        owner.turnOrder.append(person.id)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func options(for person: HouseholdMember) -> some View {
        if person.id != owner.turnOrder.first {
            Button("Goes next", systemImage: "arrow.up.to.line") { change { $0.startTurns(with: person.id) } }
            Button("Move up", systemImage: "arrow.up") { change { $0.move(person.id, by: -1) } }
        }
        if person.id != owner.turnOrder.last {
            Button("Move down", systemImage: "arrow.down") { change { $0.move(person.id, by: 1) } }
        }
        if owner.turnOrder.count > 2 {
            Button("Leave out", systemImage: "person.badge.minus") {
                change { $0.turnOrder.removeAll { $0 == person.id } }
            }
        }
    }

    private func change(_ edit: (inout ChoreDraft.Owner) -> Void) {
        withAnimation(.snappy) { edit(&owner) }
    }
}

private struct TurnRow<Options: View>: View {
    let person: HouseholdMember
    let isNext: Bool
    @ViewBuilder let options: Options
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: 12) {
            // The largest text needs the room more than the picture does.
            if !dynamicTypeSize.isAccessibilitySize {
                MemberAvatar(member: person)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(person.displayName)
                    .themeFont(.bodyStrong, in: theme)
                    .foregroundStyle(theme.primaryInk)
                Text(isNext ? "Next" : "Then")
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.secondaryInk)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            MoreMenu("Options for \(person.displayName)") { options }
        }
        .frame(minHeight: 48)
    }
}
