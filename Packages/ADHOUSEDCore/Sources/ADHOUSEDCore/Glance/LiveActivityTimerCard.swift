#if os(iOS)
import SwiftUI

/// A chore timer as a card on the Lock Screen.
struct LiveActivityTimerCard: View {
    let state: FocusTimerActivityState
    let choreID: UUID
    let face: FocusTimerActivityState.Face

    var body: some View {
        LiveActivityHeightLimit {
            Group {
                if case .done = face {
                    LiveActivityMessage(words: state.words(for: face)) {
                        LiveActivityMark(kind: .allDone, size: 44)
                    } action: {
                        LiveActivityUndoButton(choreID: choreID, choreTitle: state.choreTitle)
                    }
                } else {
                    TimerCard(state: state, choreID: choreID, face: face)
                }
            }
            .padding(14)
        }
    }
}

private struct TimerCard: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let state: FocusTimerActivityState
    let choreID: UUID
    let face: FocusTimerActivityState.Face

    var body: some View {
        // The less important parts go first when the text is large or the name is long. The buttons always stay.
        ViewThatFits(in: .vertical) {
            card(titleLines: 2, factLines: 1)
            card(titleLines: 2, factLines: 0)
            card(titleLines: 1, factLines: 0)
        }
    }

    private func card(titleLines: Int, factLines: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                if !dynamicTypeSize.isAccessibilitySize {
                    LiveActivityTimerRing(iconSymbol: state.iconSymbol, face: face, size: 48)
                }
                LiveActivityHeadline(
                    words: state.words(for: face),
                    titleStyle: .cardTitle,
                    titleLines: titleLines,
                    factLines: factLines
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                LiveActivityCountdown(face: face)
                    .themeFont(.numeral, in: theme)
                    .foregroundStyle(theme.primaryInk)
            }
            LiveActivityTimerButtons(choreID: choreID, choreTitle: state.choreTitle, face: face)
        }
    }
}
#endif
