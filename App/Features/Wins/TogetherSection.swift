import ADHOUSEDCore
import SwiftUI

/// Who did what this week. No numbers side by side: it's about what everyone brought, not about who did more.
struct TogetherSection: View {
    let highlights: [MemberHighlights]
    let home: HouseholdSnapshot

    var body: some View {
        if highlights.contains(where: { !$0.choreIDs.isEmpty }) {
            SectionHeading("Together")
                .themedListRow(top: 21, bottom: 3)
            TogetherCard(highlights: highlights, home: home)
                .themedListRow()
        }
    }
}

private struct TogetherCard: View {
    let highlights: [MemberHighlights]
    let home: HouseholdSnapshot

    var body: some View {
        let titles = Dictionary(home.everyChore.map { ($0.id, $0.title) }, uniquingKeysWith: { first, _ in first })
        VStack(alignment: .leading, spacing: 18) {
            ForEach(highlights) { person in
                if let member = home.member(person.memberID) {
                    TogetherRow(member: member, chores: Self.named(person.choreIDs, titles))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .adCard()
    }

    /// The two chores someone did most, and how many others: "Load the dishwasher", "Water the plants", "3 more".
    /// The number stays on the same line as its word.
    private static func named(_ choreIDs: [UUID], _ titles: [UUID: String]) -> [String] {
        let known = choreIDs.compactMap { titles[$0] }.prefix(2)
        let others = choreIDs.count - known.count
        if known.isEmpty { return others == 0 ? [] : [ChorePhrase.chores(others)] }
        return known + (others == 0 ? [] : ["\(others)\u{00A0}more"])
    }
}

private struct TogetherRow: View {
    let member: HouseholdMember
    let chores: [String]
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        RowOrColumn(alignment: .top, spacing: 12, columnSpacing: 6) {
            MemberAvatar(member: member)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(member.displayName)
                    .themeFont(.bodyStrong, in: theme)
                    .foregroundStyle(theme.primaryInk)
                MetaLine(chores.isEmpty ? ["A quieter week"] : chores)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
