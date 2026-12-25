import ADHOUSEDCore
import SwiftUI

/// Chores that are due but don't fit into what the check-in says today has room for.
struct SavedForLaterSection: View {
    let items: [ChoreItem]
    let home: HouseholdSnapshot
    @Binding var isExpanded: Bool
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        if !items.isEmpty {
            FoldedRow(
                title: "Saved for another day",
                count: items.count,
                isExpanded: isExpanded,
                onToggle: { isExpanded.toggle() }
            ) {
                Image(systemName: "bookmark.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.accentInk)
            }
            .themedListRow(top: 21)
            if isExpanded {
                Text("Today's check-in has no room for these. They'll be back tomorrow.")
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .themedListRow(top: 1, bottom: 1)
                ForEach(items) { item in
                    ChoreRow(item: item, home: home)
                        .themedListRow()
                }
            }
        }
    }
}
