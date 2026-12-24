import ADHOUSEDCore
import SwiftUI

/// A short question with a row of chips as answers.
struct ChipQuestion<Answer: Hashable>: View {
    let question: String
    let answers: [Answer]
    let selection: Answer?
    let title: (Answer) -> String
    /// The same answer without abbreviations.
    let spokenTitle: (Answer) -> String
    let onAnswer: (Answer) -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(question)
                .themeFont(.captionStrong, in: theme)
                .foregroundStyle(theme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            ChoiceFlow {
                ForEach(answers, id: \.self) { answer in
                    ChoiceChip(title(answer), spokenTitle: spokenTitle(answer), isChosen: answer == selection) {
                        onAnswer(answer)
                    }
                }
            }
        }
    }
}
