import SwiftUI

/// "Due today · 5 min · Sam", without the last parts where there's no room for them.
struct WidgetFacts: View {
    @Environment(\.adhousedTheme) private var theme
    let chore: WidgetChore
    var style = ThemeTextStyle.caption
    /// Off where a heading already says when the chore is due.
    var showsDue = true

    var body: some View {
        ViewThatFits(in: .horizontal) {
            if chore.ownerName != nil {
                line(chore.extent)
            }
            line(chore.duration)
            if showsDue {
                line(nil)
                line(nil, due: chore.shortDue)
                    .minimumScaleFactor(style == .microTag ? 1 : 0.88)
            }
        }
    }

    private func line(_ rest: String?, due: String? = nil) -> some View {
        let due = Text(due ?? chore.due)
            .foregroundStyle(chore.isDue ? theme.ink(for: chore.stage) : theme.secondaryInk)
            .fontWeight(chore.isDue ? .semibold : nil)
        let text = switch rest {
        case let rest? where showsDue: Text("\(due) · \(rest)")
        case let rest?: Text(rest)
        case nil: due
        }
        return text
            .themeFont(style, in: theme)
            .foregroundStyle(theme.secondaryInk)
            .lineLimit(1)
    }
}
