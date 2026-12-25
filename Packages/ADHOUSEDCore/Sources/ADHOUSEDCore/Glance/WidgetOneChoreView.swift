import SwiftUI

/// A single chore with room for everything about it, on the medium and larger widgets.
struct WidgetOneChoreView: View {
    @Environment(\.adhousedTheme) private var theme
    let chore: WidgetChore
    /// When paused reminders start again.
    var remindersReturn: String?
    let isLarge: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: isLarge ? 16 : 9) {
            WidgetHero(chore: chore, isExtraLarge: isLarge)
            FreshnessMeter(fill: chore.freshness, stage: chore.stage, height: isLarge ? 8 : 6)
            ViewThatFits(in: .vertical) {
                details(showsFirstStep: true)
                details(showsFirstStep: false)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private func details(showsFirstStep: Bool) -> some View {
        VStack(alignment: .leading, spacing: isLarge ? 10 : 3) {
            if let remindersReturn {
                WidgetPauseNote(remindersReturn: remindersReturn, style: style)
            }
            line(isLarge ? chore.lastDone : "\(chore.lastDone) · \(chore.schedule)")
            if isLarge {
                line(chore.schedule)
            }
            if showsFirstStep, !chore.firstStep.isEmpty, !chore.isDone {
                line("Start with: \(chore.firstStep)", lineLimit: isLarge ? 4 : 2)
            }
        }
    }

    private var style: ThemeTextStyle { isLarge ? .body : .caption }

    private func line(_ text: String, lineLimit: Int = 1) -> some View {
        Text(text)
            .themeFont(style, in: theme)
            .foregroundStyle(theme.secondaryInk)
            .lineLimit(lineLimit)
    }
}
