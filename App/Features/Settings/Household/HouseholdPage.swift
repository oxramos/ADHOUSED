import ADHOUSEDCore
import SwiftData
import SwiftUI

/// The home's name, who lives in it, and whose iPhone this is.
struct HouseholdPage: View {
    let home: HouseholdSnapshot
    @Environment(AppSession.self) private var session
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        let people = home.members.filter(\.stillExists)
        SettingsForm {
            if people.count > 1 {
                SettingsCard { activePersonRow(people) }
            }
            if let household = home.household {
                nameSection(household)
            }
            peopleSection(people)
            SettingsCard { sharingRow }
        }
        .animation(.snappy, value: people.map(\.id))
        .navigationTitle(SettingsPage.household.title)
    }

    // MARK: - Rows

    private func activePersonRow(_ people: [HouseholdMember]) -> some View {
        let names = Dictionary(people.map { ($0.id, $0.displayName) }) { first, _ in first }
        let activeID = home.activeMember?.id
        let selection = Binding<UUID?> {
            activeID
        } set: { id in
            guard let person = people.first(where: { $0.id == id }) else { return }
            session.usePhone(as: person, in: modelContext)
        }
        return SettingsPickerRow(
            "Who uses this iPhone",
            detail: "Their turns and reminders come here.",
            selection: selection,
            options: people.map(\.id),
            name: { id in id.flatMap { names[$0] } ?? "Nobody yet" }
        )
    }

    private func nameSection(_ household: Household) -> some View {
        SettingsSection("Name", note: "People you invite see it.") {
            SettingsTextField("Name of your home", text: household.name) { name in
                session.changeHome(household, in: modelContext) { $0.name = name }
            }
        }
    }

    private func peopleSection(_ people: [HouseholdMember]) -> some View {
        SettingsSection("People") {
            SettingsCard {
                ForEach(people) { person in
                    SettingsLinkRow(
                        person.displayName,
                        value: people.count > 1 && person.id == home.activeMember?.id ? "You" : nil,
                        icon: .person(person),
                        to: .person(person.id)
                    )
                }
                SettingsLinkRow("Add someone", icon: .symbol("person.badge.plus"), to: .newPerson)
            }
        }
    }

    private var sharingRow: some View {
        SettingsLinkRow(
            "Share this home",
            detail: preferences.sharesHome
                ? "On. Everyone sees the same chores."
                : "See the same chores on someone else's iPhone",
            icon: .symbol("person.2.fill"),
            to: .sharing
        )
    }
}
