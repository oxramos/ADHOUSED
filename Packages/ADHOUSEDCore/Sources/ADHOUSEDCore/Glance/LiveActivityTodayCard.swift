#if os(iOS)
import SwiftUI

/// Today's chores as a card on the Lock Screen.
struct LiveActivityTodayCard: View {
    let state: TodayActivityState
    let phase: TodayActivityState.Phase

    var body: some View {
        LiveActivityHeightLimit {
            Group {
                switch phase {
                case .chore(let chore, let undo) where !state.isOnTimer:
                    ChoreCard(state: state, chore: chore, undo: undo, words: state.words(for: phase))
                case .waiting(let chore, _, let undo):
                    WaitingCard(chore: chore, undo: undo, words: state.words(for: phase))
                case .paused:
                    message { LiveActivityResumeButton() }
                case .allDone(let undo?):
                    message { LiveActivityUndoButton(choreID: undo.id, choreTitle: undo.title) }
                case .chore, .allDone, .dayOver:
                    message { EmptyView() }
                }
            }
            .padding(14)
        }
    }

    private func message(@ViewBuilder action: () -> some View) -> some View {
        LiveActivityMessage(words: state.words(for: phase)) {
            LiveActivityMark(kind: phase.mark, size: 44)
        } action: {
            action()
        }
    }
}

/// The chore that is up, what can be done with it, and how far today has come.
private struct ChoreCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let state: TodayActivityState
    let chore: TodayActivityState.Chore
    let undo: TodayActivityState.FinishedChore?
    let words: ActivityWords

    var body: some View {
        // The less important parts go first when the text is large or the name is long. The buttons always stay.
        ViewThatFits(in: .vertical) {
            card(titleLines: 2, factLines: 2, showsProgress: true)
            card(titleLines: 2, factLines: 1, showsProgress: true)
            card(titleLines: 2, factLines: 1, showsProgress: false)
            card(titleLines: 2, factLines: 0, showsProgress: false)
            card(titleLines: 1, factLines: 0, showsProgress: false)
        }
    }

    private func card(titleLines: Int, factLines: Int, showsProgress: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                if !dynamicTypeSize.isAccessibilitySize {
                    LiveActivityMark(kind: .chore(chore), size: 44)
                }
                LiveActivityHeadline(
                    words: words,
                    finished: undo,
                    titleLines: titleLines,
                    factLines: factLines
                )
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(chore.id)
            .transition(reduceMotion ? .opacity : .push(from: .trailing))
            LiveActivityChoreButtons(chore: chore, undo: undo)
            if showsProgress, state.totalCount > 1 {
                LiveActivityProgress(done: state.doneCount, total: state.totalCount)
            }
        }
    }
}

/// Everything that is left was put off for a while. It can still be done early.
private struct WaitingCard: View {
    let chore: TodayActivityState.Chore
    let undo: TodayActivityState.FinishedChore?
    let words: ActivityWords

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            LiveActivityMessage(words: words) {
                LiveActivityMark(kind: .chore(chore), size: 44)
            } action: {
                LiveActivityDoneButton(choreID: chore.id, choreTitle: chore.title, kind: .secondary)
            }
            if let undo {
                HStack(spacing: 8) {
                    LiveActivityDoneNote(choreTitle: undo.title)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    LiveActivityUndoButton(choreID: undo.id, choreTitle: undo.title)
                }
            }
        }
    }
}

extension TodayActivityState.Phase {
    var mark: LiveActivityMark.Kind {
        switch self {
        case .chore(let chore, _), .waiting(let chore, _, _): .chore(chore)
        case .paused: .paused
        case .allDone: .allDone
        case .dayOver: .dayOver
        }
    }
}
#endif
