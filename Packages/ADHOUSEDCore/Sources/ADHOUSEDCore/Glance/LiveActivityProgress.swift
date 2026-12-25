#if os(iOS)
import SwiftUI
import WidgetKit

/// How far today has come: one segment for every chore, and the same in words.
struct LiveActivityProgress: View {
    @Environment(\.adhousedTheme) private var theme
    let done: Int
    let total: Int

    /// Beyond this many, segments turn into dots that nobody counts.
    private static let mostSegments = 12

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 3) {
                ForEach(0..<segmentCount, id: \.self) { index in
                    RoundedRectangle(cornerRadius: isSquared ? 1 : 2.5)
                        .fill(index < filledCount ? theme.accentPrimary : theme.primaryInk.opacity(0.14))
                }
            }
            .frame(height: 5)
            .widgetAccentable()
            Text(words)
                .themeFont(.microTag, in: theme)
                .foregroundStyle(theme.secondaryInk)
                .contentTransition(.numericText(value: Double(done)))
                .lineLimit(1)
                .fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(done == 0 ? words : "\(done) of \(ChorePhrase.chores(total)) done")
    }

    private var words: String {
        done == 0 ? "\(ChorePhrase.chores(total)) today" : "\(done) of \(total) done"
    }

    private var segmentCount: Int { min(total, Self.mostSegments) }

    private var filledCount: Int {
        guard total > Self.mostSegments else { return done }
        return Int(Double(done) / Double(total) * Double(segmentCount))
    }

    private var isSquared: Bool { theme.isTerminalHUD || theme.usesHardOffsetShadow }
}
#endif
