import ADHOUSEDCore
import SwiftUI

/// Who else does chores in this home, and how they're shared out.
struct PeopleStep: View {
    let me: PersonDraft
    @Binding var others: [PersonDraft]
    @Binding var assignment: AssignmentMode
    let onContinue: () -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        OnboardingPage(
            step: .people,
            title: "Who lives here?",
            message: "Add anyone who helps with chores. You can invite them to use the app with you later.",
            main: OnboardingAction(title: others.isEmpty ? "Just me" : "Continue", perform: leave)
        ) {
            VStack(spacing: 10) {
                myself
                ForEach(others) { person in
                    PersonCard(person: binding(for: person)) { remove(person) }
                }
                Button("Add someone", systemImage: "plus", action: addSomeone)
                    .buttonStyle(.ad(.secondary, expands: true))
            }
            if !others.isEmpty { sharing }
        }
    }

    private var myself: some View {
        HStack(spacing: 12) {
            AvatarBadge(emoji: me.emoji)
            Text(me.trimmedName.isEmpty ? "You" : "\(me.trimmedName) (you)")
                .themeFont(.bodyStrong, in: theme)
                .foregroundStyle(theme.primaryInk)
            Spacer(minLength: 0)
        }
        .adCard(padding: 12, compact: true)
        .accessibilityElement(children: .combine)
    }

    private var sharing: some View {
        SettingsSection("Who does what?", note: "You can change this for each chore.") {
            SettingsCard {
                ForEach([AssignmentMode.anyone, .alternating]) { mode in
                    EditorChoiceRow(
                        title: mode.title,
                        explanation: mode.subtitle,
                        systemImage: mode.symbolName,
                        isChosen: mode == assignment
                    ) {
                        assignment = mode
                    }
                    .padding(.horizontal, 16)
                }
            }
        }
    }

    // MARK: - Changes

    /// Looks the person up again on every read, because their card can still be fading out after they were removed.
    private func binding(for person: PersonDraft) -> Binding<PersonDraft> {
        Binding {
            others.first { $0.id == person.id } ?? person
        } set: { changed in
            guard let index = others.firstIndex(where: { $0.id == person.id }) else { return }
            others[index] = changed
        }
    }

    private func addSomeone() {
        withAnimation(.snappy) {
            others.append(PersonDraft(besides: [me.emoji] + others.map(\.emoji)))
        }
    }

    private func remove(_ person: PersonDraft) {
        withAnimation(.snappy) { others.removeAll { $0.id == person.id } }
    }

    /// Cards that were left without a name don't become people.
    private func leave() {
        others.removeAll { $0.trimmedName.isEmpty }
        onContinue()
    }
}
