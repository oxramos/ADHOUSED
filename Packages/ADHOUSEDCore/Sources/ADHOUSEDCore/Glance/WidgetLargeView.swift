import SwiftUI

/// The whole day: how it's going, what's up next, everything after that, and what can wait.
struct WidgetLargeView: View {
    let list: WidgetChoreList

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            WidgetHeader(list: list)
            WidgetHairline()
            if let upNext = list.chores.first {
                WidgetHero(chore: upNext, showsDue: list.isDueToday)
                WidgetHairline()
            }
            WidgetRows(due: Array(list.chores.dropFirst()), more: list.more, style: .regular)
            if let remindersReturn = list.remindersReturn {
                WidgetPauseNote(remindersReturn: remindersReturn)
            }
        }
    }
}
