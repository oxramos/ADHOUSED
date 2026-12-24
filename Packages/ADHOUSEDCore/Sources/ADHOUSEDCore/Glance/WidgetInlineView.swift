import SwiftUI

/// The line above the clock, as much of it as fits.
struct WidgetInlineView: View {
    let content: WidgetChoresContent

    var body: some View {
        ViewThatFits(in: .horizontal) {
            Label(wording.full, systemImage: wording.symbol)
            Label(wording.shorter, systemImage: wording.symbol)
            Label(wording.shortest, systemImage: wording.symbol)
        }
        .privacySensitive()
    }

    private var wording: (full: String, shorter: String, shortest: String, symbol: String) {
        switch content.state {
        case .chores(let list):
            let left = list.isDueToday ? "\(list.leftCount) left" : "\(list.leftCount) open"
            guard list.leftCount > 0, let next = list.chores.first(where: { !$0.isDone })?.title else {
                return ("All done for today", "All done", "All done", "checkmark.circle.fill")
            }
            return ("\(left) · \(next) next", "\(left) · \(next)", left, "checklist")
        case .oneChore(let chore):
            let symbol = chore.isDone ? "checkmark.circle.fill" : "circle"
            return ("\(chore.title) · \(chore.due)", chore.title, chore.due, symbol)
        case .message(let message):
            return (
                message.title,
                message.title,
                message.title,
                message.isDayDone ? "checkmark.circle.fill" : message.symbol
            )
        }
    }
}
