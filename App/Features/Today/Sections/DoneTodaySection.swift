import ADHOUSEDCore
import SwiftUI

/// What got done today, newest first, each with a way to take it back.
struct DoneTodaySection: View {
    let items: [DoneItem]
    let home: HouseholdSnapshot
    @Binding var isExpanded: Bool

    private static let shownAtFirst = 3

    var body: some View {
        if !items.isEmpty {
            SectionHeading("Done today", count: items.count)
                .themedListRow(top: 21, bottom: 3)
            SettingsCard {
                ForEach(isExpanded ? items : Array(items.prefix(Self.shownAtFirst))) { item in
                    DoneRow(item: item, home: home)
                        .padding(.vertical, 6)
                        .padding(.leading, 8)
                        .padding(.trailing, 6)
                }
            }
            .themedListRow()
            if items.count > Self.shownAtFirst {
                ShowMoreButton(count: items.count, isExpanded: $isExpanded)
                    .themedListRow(top: 0, bottom: 0)
            }
        }
    }
}
