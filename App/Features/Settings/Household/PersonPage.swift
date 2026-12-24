import ADHOUSEDCore
import SwiftData
import SwiftUI

/// One person's name, avatar and color, and the way to take them off the list.
struct PersonPage: View {
    let personID: UUID
    let home: HouseholdSnapshot

    @Environment(AppSession.self) private var session
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var isAskingToRemove = false
    /// Removing waits until this page is gone, because someone who was removed can't be read any more.
    @State private var removesWhenGone = false

    var body: some View {
        let people = home.members.filter(\.stillExists)
        let person = people.first { $0.id == personID }
        SettingsForm {
            if let person {
                details(of: person)
                if people.count > 1 { removeButton(for: person, others: people.filter { $0.id != personID }) }
            }
        }
        .navigationTitle(person?.displayName ?? "")
        .onChange(of: person == nil) { _, isGone in
            // Someone else can remove them while their page is open here.
            if isGone { dismiss() }
        }
        .onDisappear {
            guard removesWhenGone else { return }
            session.attempt { try TaskActionService.removePerson(memberID: personID, in: modelContext) }
        }
    }

    // MARK: - Details

    @ViewBuilder
    private func details(of person: HouseholdMember) -> some View {
        let avatar = binding(to: \.emoji, of: person)
        MemberAvatar(member: person, size: 96)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
        SettingsSection("Name") {
            SettingsTextField("Name", text: person.displayName) { name in
                session.changePerson(personID, in: modelContext) { $0.displayName = name }
            }
        }
        SettingsSection("Avatar") {
            VStack(spacing: 12) {
                AvatarPicker(selection: avatar)
                TypedAvatarField(avatar: avatar)
            }
            .adCard(padding: 10)
        }
        SettingsSection("Color") {
            PersonColorPicker(selection: binding(to: \.accentHex, of: person))
                .adCard(padding: 10)
        }
    }

    private func binding(
        to detail: ReferenceWritableKeyPath<HouseholdMember, String>,
        of person: HouseholdMember
    ) -> Binding<String> {
        let current = person[keyPath: detail]
        return Binding {
            current
        } set: { new in
            session.changePerson(personID, in: modelContext) { $0[keyPath: detail] = new }
        }
    }

    // MARK: - Removing

    private func removeButton(for person: HouseholdMember, others: [HouseholdMember]) -> some View {
        Button("Remove from this home") { isAskingToRemove = true }
            .buttonStyle(.ad(.destructive, expands: true))
            .confirmationDialog(
                "Remove \(person.displayName)?",
                isPresented: $isAskingToRemove,
                titleVisibility: .visible
            ) {
                Button("Remove \(person.displayName)", role: .destructive) {
                    removesWhenGone = true
                    dismiss()
                }
            } message: {
                Text(consequences(for: person, others: others))
            }
    }

    private func consequences(for person: HouseholdMember, others: [HouseholdMember]) -> String {
        let onlyOther = others.count == 1 ? others.first?.displayName : nil
        var sentences = [
            "Chores you take turns on go to \(onlyOther ?? "the others").",
            "Chores that were only theirs can be done by anyone.",
            "What they did stays in your history."
        ]
        if person.id == home.activeMember?.id, let next = others.first {
            sentences.append("\(next.displayName) uses this iPhone from then on.")
        }
        if preferences.isAcceptedCloudShareParticipant {
            sentences.append("If they use this home on their own iPhone, they can still open it there.")
        } else if preferences.sharesHome {
            sentences.append("If they joined on their own iPhone, they can still open this home until you stop sharing it.")
        }
        return sentences.joined(separator: " ")
    }
}
