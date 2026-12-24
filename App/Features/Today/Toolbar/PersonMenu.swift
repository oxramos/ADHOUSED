import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Whose Today this is. In a shared home it takes one tap to hand the iPhone over.
struct PersonMenu: View {
    let home: HouseholdSnapshot
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    var body: some View {
        if let person = home.activeMember {
            Menu {
                Section("Who's using this iPhone?") {
                    ForEach(home.members) { member in
                        MenuChoice("\(member.emoji) \(member.displayName)", value: member.id, selection: phoneOwner)
                    }
                }
                Button("Household and sharing", systemImage: "person.2") { session.present(.sharing) }
            } label: {
                MemberAvatar(member: person, size: 32)
            }
            .accessibilityLabel("\(person.displayName) is using this iPhone")
            .accessibilityHint("Switches to someone else")
        }
    }

    private var phoneOwner: Binding<UUID?> {
        Binding {
            home.activeMember?.id
        } set: { id in
            guard let person = home.member(id) else { return }
            session.usePhone(as: person, in: modelContext)
        }
    }
}
