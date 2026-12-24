import ADHOUSEDCore
import SwiftUI

/// Joining a home brings its people along, and only whoever holds this iPhone knows which of them they are.
struct WhoAreYouCard: View {
    let people: [HouseholdMember]
    let onChoose: (HouseholdMember) -> Void
    let onAdd: (PersonDraft) -> Void
    @State private var isNew = false
    @State private var me = PersonDraft()
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Which one is you?")
                    .themeFont(.title, in: theme)
                    .foregroundStyle(theme.primaryInk)
                Text("Then your turns and reminders come to this iPhone.")
                    .themeFont(.body, in: theme)
                    .foregroundStyle(theme.secondaryInk)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            if isNew { newPerson } else { choices }
        }
        .adCard(.focused)
    }

    private var choices: some View {
        VStack(spacing: 8) {
            ForEach(people) { person in
                Button { onChoose(person) } label: { choice(person) }
                    .buttonStyle(.pressableRow)
                    .accessibilityLabel("I'm \(person.displayName)")
            }
            Button("I'm not on the list") {
                me = PersonDraft(besides: people.map(\.emoji))
                withAnimation(.snappy) { isNew = true }
            }
            .buttonStyle(.ad(.quiet, expands: true))
        }
    }

    private func choice(_ person: HouseholdMember) -> some View {
        RowOrColumn(spacing: 12, columnSpacing: 6) {
            MemberAvatar(member: person, size: 40)
            Text(person.displayName)
                .themeFont(.bodyStrong, in: theme)
                .foregroundStyle(theme.primaryInk)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("That's me")
                .themeFont(.captionStrong, in: theme)
                .foregroundStyle(theme.accentInk)
        }
        .padding(10)
        .background(theme.canvasSecondary, in: theme.cardShape(compact: true))
    }

    private var newPerson: some View {
        VStack(spacing: 12) {
            PersonFields(person: $me, isOwner: true)
            Button("Add me") { onAdd(me) }
                .buttonStyle(.ad(.primary, size: .large, expands: true))
                .disabled(me.trimmedName.isEmpty)
            Button("Back to the list") {
                withAnimation(.snappy) { isNew = false }
            }
            .buttonStyle(.ad(.quiet, expands: true))
        }
    }
}
