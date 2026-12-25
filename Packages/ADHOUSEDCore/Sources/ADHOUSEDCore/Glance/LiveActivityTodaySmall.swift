#if os(iOS)
import SwiftUI

/// Today's chores on a watch and in a car.
struct LiveActivityTodaySmall: View {
    @Environment(\.adhousedTheme) private var theme
    let state: TodayActivityState
    let phase: TodayActivityState.Phase

    var body: some View {
        // Only cars have this much room. They switch buttons off, so there the words have to be enough.
        ViewThatFits(in: .horizontal) {
            info(markSize: 44, isRoomy: true)
                .frame(minWidth: 200, idealWidth: 200, maxWidth: .infinity)
            watch
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    @ViewBuilder private var watch: some View {
        switch phase {
        case .chore(_, let undo?), .allDone(let undo?):
            // What comes next moves up once this can't be taken back anymore.
            LiveActivityWatchUndoRow(choreID: undo.id, choreTitle: undo.title)
        case .chore(let chore, _), .waiting(let chore, _, _):
            // Also while the timer runs, because its own activity has no button here before the time is up.
            LiveActivityWatchRow(
                choreID: chore.id,
                choreTitle: chore.title,
                color: theme.color(for: chore.stage),
                words: state.shortWords(for: phase)
            )
        case .paused, .allDone, .dayOver:
            info(markSize: 32, isRoomy: false)
        }
    }

    private func info(markSize: CGFloat, isRoomy: Bool) -> some View {
        HStack(spacing: 10) {
            LiveActivityMark(kind: phase.mark, size: markSize)
            LiveActivitySmallHeadline(words: state.shortWords(for: phase), finished: phase.undo, isRoomy: isRoomy)
        }
    }
}
#endif
