import ADHOUSEDCore
import SwiftUI

/// A whole section in one line, until someone wants to see what's in it.
struct FoldedRow<Icon: View>: View {
    let title: String
    let count: Int
    let isExpanded: Bool
    let onToggle: () -> Void
    @ViewBuilder let icon: Icon
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        Button {
            HapticsEngine.shared.playMechanicalTap()
            withAnimation(reduceMotion ? nil : .snappy) { onToggle() }
        } label: {
            HStack(spacing: 12) {
                icon
                    .frame(width: 34, height: 34)
                    .accessibilityHidden(true)
                words
                Image(systemName: "chevron.down")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(theme.secondaryInk)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .adCard(padding: 12, compact: true)
        }
        .buttonStyle(.pressableRow)
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
        .accessibilityAddTraits(.isHeader)
    }

    /// In one line, or the number below the title when the text is large.
    private var words: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                name
                Spacer(minLength: 0)
                amount
            }
            VStack(alignment: .leading, spacing: 2) {
                name
                amount
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var name: some View {
        Text(title)
            .themeFont(.cardTitle, in: theme)
            .foregroundStyle(theme.primaryInk)
    }

    private var amount: some View {
        Text(ChorePhrase.chores(count))
            .themeFont(.caption, in: theme)
            .foregroundStyle(theme.secondaryInk)
    }
}
