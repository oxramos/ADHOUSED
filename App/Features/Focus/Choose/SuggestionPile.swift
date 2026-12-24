import ADHOUSEDCore
import SwiftUI

/// The chore on top of the pile. Another one comes up from underneath with "Something else".
struct SuggestionPile: View {
    let item: ChoreItem
    let suggestion: ChoreSuggestion
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let note = suggestion.note {
                Text(note)
                    .themeFont(.body, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ZStack {
                SuggestionCard(item: item, reason: suggestion.reason)
                    .id(item.id)
                    .transition(CardShuffle(isCalm: reduceMotion))
            }
        }
    }
}

/// The card on top slides off while the next one comes up from underneath. Calm, they only fade.
private struct CardShuffle: Transition {
    let isCalm: Bool

    func body(content: Content, phase: TransitionPhase) -> some View {
        let isArriving = phase == .willAppear && !isCalm
        let isLeaving = phase == .didDisappear && !isCalm
        content
            .scaleEffect(isArriving ? 0.92 : 1)
            .rotationEffect(.degrees(isLeaving ? -5 : 0))
            .offset(x: isLeaving ? -320 : 0, y: isArriving ? 14 : 0)
            .opacity(phase.isIdentity ? 1 : 0)
    }
}
