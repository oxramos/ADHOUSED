#if os(iOS)
import SwiftUI
import WidgetKit

/// Today's Live Activity in the Dynamic Island.
public struct LiveActivityTodayIsland: View {
    private let state: TodayActivityState
    private let phase: TodayActivityState.Phase
    private let part: LiveActivityIslandPart

    public init(_ state: TodayActivityState, isStale: Bool, part: LiveActivityIslandPart) {
        self.state = state
        phase = state.phase(isStale: isStale)
        self.part = part
    }

    public var body: some View {
        content.liveActivityIsland(state.look)
    }

    @ViewBuilder private var content: some View {
        switch part {
        case .compactLeading, .minimal:
            LiveActivityMark(kind: phase.mark, size: 24)
        case .compactTrailing:
            if phase.hasChoresLeft { ChoreCount(left: state.remainingCount, done: state.doneCount, size: 24) }
        case .leading:
            LiveActivityMark(kind: phase.mark, size: 44)
        case .trailing:
            if phase.hasChoresLeft { ChoreCount(left: state.remainingCount, done: state.doneCount, size: 44) }
        case .center:
            LiveActivityHeadline(words: state.words(for: phase), finished: phase.undo, alignment: .center)
        case .bottom:
            bottom
        }
    }

    @ViewBuilder private var bottom: some View {
        switch phase {
        case .chore(let chore, let undo) where !state.isOnTimer:
            LiveActivityChoreButtons(chore: chore, undo: undo)
        case .waiting(let chore, _, let undo):
            HStack(spacing: 4) {
                LiveActivityDoneButton(choreID: chore.id, choreTitle: chore.title, kind: .secondary, expands: true)
                if let undo { LiveActivityUndoButton(choreID: undo.id, choreTitle: undo.title) }
            }
        case .paused:
            LiveActivityResumeButton(expands: true)
        case .allDone(let undo?):
            LiveActivityUndoButton(choreID: undo.id, choreTitle: undo.title)
        case .chore, .allDone, .dayOver:
            EmptyView()
        }
    }
}

/// How many chores are left, in a ring that fills up with every one that's done.
private struct ChoreCount: View {
    @Environment(\.adhousedTheme) private var theme
    let left: Int
    let done: Int
    let size: CGFloat

    var body: some View {
        ZStack {
            ProgressRing(fraction: Double(done) / Double(max(1, done + left)), lineWidth: max(2, size * 0.065))
            Text("\(left)")
                .font(.system(size: size * 0.5, weight: .semibold, design: theme.fontDesign))
                .monospacedDigit()
                .foregroundStyle(theme.primaryInk)
                .contentTransition(.numericText(value: Double(left)))
        }
        .frame(width: size, height: size)
        .widgetAccentable()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(ChorePhrase.chores(left)) left")
    }
}
#endif
