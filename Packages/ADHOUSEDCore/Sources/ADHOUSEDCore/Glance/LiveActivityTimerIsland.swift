#if os(iOS)
import SwiftUI
import WidgetKit

/// A chore timer in the Dynamic Island.
public struct LiveActivityTimerIsland: View {
    private let state: FocusTimerActivityState
    private let choreID: UUID
    private let face: FocusTimerActivityState.Face
    private let part: LiveActivityIslandPart

    public init(
        _ state: FocusTimerActivityState,
        attributes: FocusTimerActivityAttributes,
        isStale: Bool,
        part: LiveActivityIslandPart
    ) {
        self.init(state, choreID: attributes.choreID, face: state.face(isStale: isStale), part: part)
    }

    init(
        _ state: FocusTimerActivityState,
        choreID: UUID,
        face: FocusTimerActivityState.Face,
        part: LiveActivityIslandPart
    ) {
        self.state = state
        self.choreID = choreID
        self.face = face
        self.part = part
    }

    public var body: some View {
        content.liveActivityIsland(state.look)
    }

    @ViewBuilder private var content: some View {
        switch part {
        case .compactLeading, .minimal:
            mark(size: 24)
        case .compactTrailing:
            CompactCountdown(face: face)
        case .leading:
            mark(size: 44)
        case .trailing:
            ExpandedCountdown(face: face)
        case .center:
            LiveActivityHeadline(words: state.words(for: face), titleStyle: .cardTitle, alignment: .center)
        case .bottom:
            if case .done = face {
                LiveActivityUndoButton(choreID: choreID, choreTitle: state.choreTitle)
            } else {
                LiveActivityTimerButtons(choreID: choreID, choreTitle: state.choreTitle, face: face)
            }
        }
    }

    @ViewBuilder private func mark(size: CGFloat) -> some View {
        if case .done = face {
            LiveActivityMark(kind: .allDone, size: size)
        } else {
            LiveActivityTimerRing(iconSymbol: state.iconSymbol, face: face, size: size)
        }
    }
}

private struct ExpandedCountdown: View {
    @Environment(\.adhousedTheme) private var theme
    let face: FocusTimerActivityState.Face

    var body: some View {
        LiveActivityCountdown(face: face)
            .themeFont(.title, in: theme)
            .foregroundStyle(theme.primaryInk)
            // The island would rather shrink the time than make room for it.
            .fixedSize()
            // Level with the ring on the other side.
            .frame(height: 44)
    }
}

private struct CompactCountdown: View {
    let face: FocusTimerActivityState.Face

    var body: some View {
        if #available(iOS 27, *) {
            CountdownIfRoom(face: face)
        } else {
            CompactTime(face: face)
        }
    }
}

/// Where the island is only two small circles, a time wouldn't fit. The ring next to it tells the same.
@available(iOS 27, *)
private struct CountdownIfRoom: View {
    @Environment(\.isDynamicIslandLimitedInWidth) private var isLimitedInWidth
    let face: FocusTimerActivityState.Face

    var body: some View {
        if !isLimitedInWidth { CompactTime(face: face) }
    }
}

private struct CompactTime: View {
    @Environment(\.adhousedTheme) private var theme
    let face: FocusTimerActivityState.Face

    var body: some View {
        Group {
            if face == .timeIsUp {
                Image(systemName: "bell.fill")
                    .accessibilityLabel("Time's up")
            } else {
                LiveActivityCountdown(face: face, showsHours: false)
            }
        }
        .themeFont(.subheadlineStrong, in: theme)
        .foregroundStyle(theme.accentInk)
    }
}
#endif
