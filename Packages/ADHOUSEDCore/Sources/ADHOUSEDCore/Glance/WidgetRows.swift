import SwiftUI

/// As many chores as there is room for: first what's due, then what can wait.
struct WidgetRows: View {
    @Environment(\.adhousedTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    let due: [WidgetChore]
    let more: WidgetMoreChores?
    let style: WidgetRow.Style
    /// Off where something above the rows already says what they are.
    var showsHeading = true

    var body: some View {
        GeometryReader { space in
            let fit = WidgetRowFit(
                height: space.size.height,
                rowHeights: rowHeights,
                headingHeight: headingHeight,
                dueCount: due.count,
                moreCount: more?.chores.count ?? 0
            )
            VStack(alignment: .leading, spacing: 0) {
                ForEach(due.prefix(fit.dueCount)) { chore in
                    WidgetRow(chore: chore, style: style, height: fit.rowHeight)
                }
                if let more, fit.moreCount > 0 {
                    if headingHeight > 0 { heading(more.kind.heading) }
                    ForEach(more.chores.prefix(fit.moreCount)) { chore in
                        WidgetRow(
                            chore: chore,
                            style: style,
                            height: fit.rowHeight,
                            isComingUp: more.kind == .comingUp
                        )
                    }
                }
            }
        }
    }

    private var rowHeights: ClosedRange<CGFloat> {
        switch style {
        case .compact: 28 * textScale ... 36 * textScale
        case .regular: 40 * textScale ... 50 * textScale
        }
    }

    /// Single-line rows say "Tomorrow" at their end, which makes a heading unnecessary.
    private var headingHeight: CGFloat {
        style == .regular && showsHeading ? 28 * textScale : 0
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .themeFont(.captionStrong, in: theme)
            .foregroundStyle(theme.secondaryInk)
            .lineLimit(1)
            .frame(height: headingHeight, alignment: .bottomLeading)
            .accessibilityAddTraits(.isHeader)
    }
}
