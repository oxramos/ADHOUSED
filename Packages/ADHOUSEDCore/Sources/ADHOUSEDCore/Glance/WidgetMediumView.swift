import SwiftUI

/// What's up next, and the chores after it.
struct WidgetMediumView: View {
    let list: WidgetChoreList

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let upNext = list.chores.first {
                WidgetHero(chore: upNext)
                WidgetHairline()
                    .padding(.top, 5)
                    .padding(.bottom, 3)
            }
            WidgetRows(due: Array(list.chores.dropFirst()), more: list.more, style: .compact)
            if let remindersReturn = list.remindersReturn {
                WidgetPauseNote(remindersReturn: remindersReturn)
            }
        }
    }
}
