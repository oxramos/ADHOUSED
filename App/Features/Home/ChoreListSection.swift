import ADHOUSEDCore
import SwiftUI

/// Part of a list of chores: a heading and its rows, with the app's usual distances between them.
struct ChoreListSection: View {
    let title: String?
    let items: [ChoreItem]
    let home: HouseholdSnapshot
    var showsRoom = true

    var body: some View {
        if !items.isEmpty {
            if let title {
                SectionHeading(title, count: items.count)
                    .themedListRow(top: 21, bottom: 3)
            }
            ForEach(items) { item in
                ChoreRow(item: item, home: home, showsRoom: showsRoom)
                    .themedListRow()
            }
        }
    }
}
