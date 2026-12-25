import ADHOUSEDCore
import SwiftUI

/// What the other people in the home have to do today, one line for each of them. Useful to know, and easy to ignore.
struct OthersTodaySection: View {
    let days: [TodayPlan.PersonDay]
    let home: HouseholdSnapshot
    @Binding var expanded: Set<TodaySection>
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        ForEach(days) { day in
            let section = TodaySection.person(day.id)
            let isExpanded = expanded.contains(section)
            FoldedRow(
                title: title(for: day.person),
                count: day.items.count,
                isExpanded: isExpanded,
                onToggle: { expanded.formSymmetricDifference([section]) }
            ) {
                if let person = day.person {
                    MemberAvatar(member: person)
                } else {
                    Image(systemName: "person.fill.questionmark")
                        .foregroundStyle(theme.secondaryInk)
                }
            }
            .themedListRow(top: day.id == days.first?.id ? 21 : 5)
            if isExpanded {
                ForEach(day.items) { item in
                    ChoreRow(item: item, home: home)
                        .themedListRow()
                }
            }
        }
    }

    private func title(for person: HouseholdMember?) -> String {
        person.map { "\($0.displayName)'s today" } ?? "Someone else's today"
    }
}
