import ADHOUSEDCore
import SwiftUI

/// The last eight weeks as a line with a dot for every time the chore was done, and the rhythm they add up to.
struct ChoreRhythmCard: View {
    let history: ChoreHistory
    let isShared: Bool
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(summary)
                .themeFont(.bodyStrong, in: theme)
                .foregroundStyle(theme.primaryInk)
                .fixedSize(horizontal: false, vertical: true)
            if !history.recent.isEmpty {
                timeline
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .adCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    /// "You do this about every 8 days".
    private var summary: String {
        guard let days = history.usualDays else { return total }
        let rhythm = "about \(ChorePhrase.interval(unit: .days, count: days).midSentence)"
        return isShared ? "This gets done \(rhythm)" : "You do this \(rhythm)"
    }

    private var total: String {
        history.entries.count == 1 ? "Done once so far" : "Done \(history.entries.count) times so far"
    }

    private var spoken: String {
        let recent = history.recent.count
        let times = recent == 1 ? "Once" : "\(recent) times"
        return recent == 0 ? summary : "\(summary). \(times) in the last \(ChoreHistory.weeksShown) weeks."
    }

    // MARK: Timeline

    private var timeline: some View {
        VStack(spacing: 6) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(theme.secondaryInk.opacity(0.25))
                        .frame(height: 2)
                    ForEach(history.recent, id: \.entry.id) { recent in
                        dot(isPartial: recent.entry.isPartial)
                            .offset(x: (proxy.size.width - dotSize) * recent.position)
                    }
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 14)
            HStack {
                Text("\(ChoreHistory.weeksShown) weeks ago")
                Spacer(minLength: 8)
                Text("Today")
            }
            .themeFont(.caption, in: theme)
            .foregroundStyle(theme.secondaryInk)
        }
    }

    /// Small enough that the dots of a daily chore don't run together.
    private var dotSize: CGFloat {
        switch history.recent.count {
        case ...14: 12
        case ...28: 8
        default: 5
        }
    }

    /// "Did some" is a ring, so it doesn't depend on a shade of the same color.
    @ViewBuilder
    private func dot(isPartial: Bool) -> some View {
        if isPartial {
            Circle()
                .fill(theme.cardSurface)
                .strokeBorder(theme.freshColor, lineWidth: max(1, dotSize / 5))
                .frame(width: dotSize, height: dotSize)
        } else {
            Circle()
                .fill(theme.freshColor)
                .frame(width: dotSize, height: dotSize)
        }
    }
}
