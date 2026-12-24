#if os(iOS)
import SwiftUI

/// A chore timer on a watch and in a car.
struct LiveActivityTimerSmall: View {
    @Environment(\.adhousedTheme) private var theme
    let state: FocusTimerActivityState
    let choreID: UUID
    let face: FocusTimerActivityState.Face

    var body: some View {
        // Only cars have this much room. They switch buttons off, so there the words have to be enough.
        ViewThatFits(in: .horizontal) {
            info(markSize: 48, isRoomy: true)
                .frame(minWidth: 200, idealWidth: 200, maxWidth: .infinity)
            if face == .timeIsUp {
                LiveActivityWatchRow(
                    choreID: choreID,
                    choreTitle: state.choreTitle,
                    color: theme.accentPrimary,
                    words: state.words(for: face)
                )
            } else {
                info(markSize: 36, isRoomy: false)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    private func info(markSize: CGFloat, isRoomy: Bool) -> some View {
        HStack(spacing: 10) {
            switch face {
            case .running, .paused:
                LiveActivityTimerRing(iconSymbol: state.iconSymbol, face: face, size: markSize)
                TimeAndName(choreTitle: state.choreTitle, face: face, isRoomy: isRoomy)
            case .timeIsUp:
                LiveActivityTimerRing(iconSymbol: state.iconSymbol, face: face, size: markSize)
                LiveActivitySmallHeadline(words: state.words(for: face), isRoomy: isRoomy)
            case .done:
                LiveActivityMark(kind: .allDone, size: markSize)
                LiveActivitySmallHeadline(words: state.words(for: face), isRoomy: isRoomy)
            }
        }
    }
}

/// The time left above the name of the chore. The time gets a little smaller before the name gets cut off.
private struct TimeAndName: View {
    @Environment(\.adhousedTheme) private var theme
    let choreTitle: String
    let face: FocusTimerActivityState.Face
    let isRoomy: Bool

    var body: some View {
        ViewThatFits(in: .vertical) {
            lines(timeStyle: isRoomy ? .numeral : .title, nameLines: 2)
            lines(timeStyle: isRoomy ? .title : .sectionTitle, nameLines: 2)
            lines(timeStyle: isRoomy ? .title : .sectionTitle, nameLines: 1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func lines(timeStyle: ThemeTextStyle, nameLines: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            LiveActivityCountdown(face: face)
                .themeFont(timeStyle, in: theme)
                .foregroundStyle(theme.primaryInk)
            MetaLine(name, style: isRoomy ? .captionStrong : .microTag)
                .lineLimit(nameLines)
        }
    }

    private var name: [String] {
        if case .paused = face { ["Paused", choreTitle] } else { [choreTitle] }
    }
}
#endif
