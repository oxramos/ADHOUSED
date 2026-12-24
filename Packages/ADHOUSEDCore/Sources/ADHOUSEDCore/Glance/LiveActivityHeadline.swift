#if os(iOS)
import SwiftUI

/// The words of a Live Activity: a title with its facts below. For a few seconds after a chore was done, the facts make
/// room for a line that says so.
struct LiveActivityHeadline: View {
    let words: ActivityWords
    var finished: TodayActivityState.FinishedChore?
    var titleStyle = ThemeTextStyle.sectionTitle
    var titleLines = 2
    /// Zero leaves the facts out.
    var factLines = 1
    var alignment = HorizontalAlignment.leading

    var body: some View {
        VStack(alignment: alignment, spacing: 3) {
            // Large when it fits on one line, and a little smaller on two lines when it doesn't.
            ViewThatFits(in: .horizontal) {
                SalientText(words.title, style: titleStyle, lineLimit: 1)
                SalientText(words.title, style: .cardTitle, lineLimit: titleLines)
            }
            if let finished {
                LiveActivityDoneNote(choreTitle: finished.title)
            } else if factLines > 0, !words.facts.isEmpty {
                MetaLine(words.facts, style: .captionStrong)
                    .lineLimit(factLines)
                    .accessibilityLabel(words.spokenFacts)
            }
        }
        .multilineTextAlignment(alignment == .center ? .center : .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Says that the last chore counted, for as long as it can be taken back.
struct LiveActivityDoneNote: View {
    @Environment(\.adhousedTheme) private var theme
    let choreTitle: String
    var style = ThemeTextStyle.captionStrong

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "checkmark")
                .imageScale(.small)
            // A long name gets shorter, and "done" never disappears.
            Text(choreTitle)
            Text("done")
                .layoutPriority(1)
        }
        .themeFont(style, in: theme)
        .foregroundStyle(theme.freshInk)
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(choreTitle) is done")
    }
}
#endif
