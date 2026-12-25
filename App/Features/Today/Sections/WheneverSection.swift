import ADHOUSEDCore
import SwiftUI

/// Chores without a due day. The first few are enough to pick from.
struct WheneverSection: View {
    let items: [ChoreItem]
    let home: HouseholdSnapshot
    @Binding var isExpanded: Bool

    private static let shownAtFirst = 3

    var body: some View {
        if !items.isEmpty {
            SectionHeading("Whenever you can", count: items.count)
                .themedListRow(top: 21, bottom: 3)
            ForEach(isExpanded ? items : Array(items.prefix(Self.shownAtFirst))) { item in
                WheneverRow(item: item, home: home)
                    .themedListRow()
            }
            if items.count > Self.shownAtFirst {
                ShowMoreButton(count: items.count, isExpanded: $isExpanded)
                    .themedListRow(top: 0, bottom: 0)
            }
        }
    }
}
