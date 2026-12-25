#if os(iOS)
import SwiftUI

/// A title and its facts where there's little room for either, like on a watch.
struct LiveActivitySmallHeadline: View {
    let words: ActivityWords
    var finished: TodayActivityState.FinishedChore?
    /// A car has more room than a watch, and its screen is farther away.
    var isRoomy = false
    /// Whether the title gets shorter before the facts disappear.
    var needsFacts = false

    var body: some View {
        ViewThatFits(in: .vertical) {
            lines(titleStyle: isRoomy ? .sectionTitle : titleStyle, titleLines: 2, factLines: 2)
            lines(titleStyle: titleStyle, titleLines: 2, factLines: 1)
            lines(titleStyle: titleStyle, titleLines: needsFacts ? 1 : 2, factLines: needsFacts ? 1 : 0)
            lines(titleStyle: titleStyle, titleLines: 1, factLines: 0)
        }
        .allowsTightening(true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var titleStyle: ThemeTextStyle { isRoomy ? .cardTitle : .subheadlineStrong }
    private var factStyle: ThemeTextStyle { isRoomy ? .captionStrong : .microTag }

    private func lines(titleStyle: ThemeTextStyle, titleLines: Int, factLines: Int) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            SalientText(words.title, style: titleStyle, lineLimit: titleLines)
            if factLines > 0 {
                if let finished {
                    LiveActivityDoneNote(choreTitle: finished.title, style: factStyle)
                } else if !words.facts.isEmpty {
                    MetaLine(words.facts, style: factStyle)
                        .lineLimit(factLines)
                        .accessibilityLabel(words.spokenFacts)
                }
            }
        }
    }
}
#endif
