import ADHOUSEDCore
import SwiftData
import SwiftUI

/// A name and an avatar are enough to put someone on the list.
struct NewPersonPage: View {
    private let home: HouseholdSnapshot
    @State private var person: PersonDraft
    @Environment(AppSession.self) private var session
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    init(home: HouseholdSnapshot) {
        self.home = home
        person = PersonDraft(besides: home.members.map(\.emoji))
    }

    var body: some View {
        SettingsForm {
            VStack(alignment: .leading, spacing: 8) {
                PersonFields(person: $person, isOwner: false)
                    .adCard()
                SettingsNote("After this you can give them chores. To see the same list on their iPhone, share this home with them.")
            }
        }
        .safeAreaBar(edge: .bottom) {
            Button(person.trimmedName.isEmpty ? "Add someone" : "Add \(person.trimmedName)", action: add)
                .buttonStyle(.ad(.primary, size: .large, expands: true))
                .disabled(person.trimmedName.isEmpty)
                .padding(.horizontal, 18)
                .padding(.bottom, 8)
        }
        .navigationTitle("Add someone")
    }

    private func add() {
        if session.addPerson(person, to: home, in: modelContext) { dismiss() }
    }
}
