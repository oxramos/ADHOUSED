#if os(iOS)
import SwiftUI

/// The app's Live Activities drawn with sample chores, for showing people what to expect in Settings.
///
/// These are the real views. Only the shape around them, which the system draws on a real Lock Screen, is made here.
public struct LiveActivityPreview: View {
    public enum Kind: CaseIterable, Sendable {
        case today
        case timer
    }

    public enum Placement: Sendable {
        case lockScreen
        case dynamicIsland
    }

    private let kind: Kind
    private let placement: Placement

    public init(_ kind: Kind, placement: Placement = .lockScreen) {
        self.kind = kind
        self.placement = placement
    }

    public var body: some View {
        Group {
            switch placement {
            case .lockScreen: LockScreenPreview(kind: kind)
            case .dynamicIsland: DynamicIslandPreview(kind: kind)
            }
        }
        .environment(\.liveActivitySetting, LiveActivitySetting(frozenTime: LiveActivitySample.time))
        // Someone's text size applies to the real thing. Here it would only push the sample out of its frame.
        .dynamicTypeSize(.large)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(description)
        .accessibilityAddTraits(.isImage)
    }

    private var description: String {
        switch (kind, placement) {
        case (.today, .lockScreen):
            "Live Activity with the next chore, buttons to finish, start or postpone it, and today's progress"
        case (.today, .dynamicIsland):
            "Dynamic Island with the next chore and the number of chores left"
        case (.timer, .lockScreen):
            "Live Activity with a chore timer and buttons to finish, pause or extend it"
        case (.timer, .dynamicIsland):
            "Dynamic Island with a chore timer counting down"
        }
    }
}

/// A Live Activity in the theme of the screen around it.
private struct LockScreenPreview: View {
    @Environment(\.adhousedTheme) private var theme
    let kind: LiveActivityPreview.Kind

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        card
            .background(theme.canvasBackground, in: shape)
            .overlay { shape.strokeBorder(theme.hairline, lineWidth: 1) }
            .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
    }

    @ViewBuilder private var card: some View {
        switch kind {
        case .today:
            let state = TodayActivityState.sample(look: .current)
            LiveActivityTodayCard(state: state, phase: state.phase(isStale: false))
        case .timer:
            let state = FocusTimerActivityState.sample(look: .current)
            LiveActivityTimerCard(
                state: state,
                choreID: LiveActivitySample.choreID,
                face: state.face(isStale: false, now: LiveActivitySample.time)
            )
        }
    }
}

/// The island as it is most of the time, and below it how it looks when it's pressed and held.
private struct DynamicIslandPreview: View {
    let kind: LiveActivityPreview.Kind

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                part(.compactLeading)
                // The camera is in the middle.
                Spacer()
                part(.compactTrailing)
            }
            .padding(.horizontal, 7)
            .frame(width: 230, height: 37)
            .background(.black, in: Capsule())

            VStack(spacing: 6) {
                HStack(spacing: 12) {
                    part(.leading)
                    part(.center).frame(maxWidth: .infinity)
                    part(.trailing)
                }
                part(.bottom)
            }
            .padding(18)
            .background(.black, in: RoundedRectangle(cornerRadius: 40, style: .continuous))
        }
    }

    @ViewBuilder private func part(_ part: LiveActivityIslandPart) -> some View {
        switch kind {
        case .today:
            LiveActivityTodayIsland(.sample(look: .current), isStale: false, part: part)
        case .timer:
            let state = FocusTimerActivityState.sample(look: .current)
            LiveActivityTimerIsland(
                state,
                choreID: LiveActivitySample.choreID,
                face: state.face(isStale: false, now: LiveActivitySample.time),
                part: part
            )
        }
    }
}
#endif
