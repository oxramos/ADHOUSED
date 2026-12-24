import SwiftUI

/// Everything below the card, from what's due next to what's done.
struct TodaySections: View {
    let plan: TodayPlan
    let home: HouseholdSnapshot
    /// Not when only one room shows anyway.
    let showsRoom: Bool
    @Binding var expanded: Set<TodaySection>

    var body: some View {
        ChoreListSection(title: "Also today", items: plan.alsoToday, home: home, showsRoom: showsRoom)
        OthersTodaySection(days: plan.others, home: home, expanded: $expanded)
        SavedForLaterSection(items: plan.savedForLater, home: home, isExpanded: expansion(of: .saved))
        WheneverSection(items: plan.whenever, home: home, isExpanded: expansion(of: .whenever))
        DoneTodaySection(items: plan.done, home: home, isExpanded: expansion(of: .done))
    }

    private func expansion(of section: TodaySection) -> Binding<Bool> {
        Binding {
            expanded.contains(section)
        } set: { isExpanded in
            if isExpanded { expanded.insert(section) } else { expanded.remove(section) }
        }
    }
}
