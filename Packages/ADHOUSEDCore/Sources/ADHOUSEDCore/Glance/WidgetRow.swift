import SwiftUI

/// One chore on a line. Tapping it opens the chore, only the check completes it.
struct WidgetRow: View {
    enum Style {
        /// A single line: the title and how long it takes.
        case compact
        /// Two lines: the title and its facts.
        case regular
    }

    @Environment(\.adhousedTheme) private var theme
    @Environment(\.widgetSurface) private var surface
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let chore: WidgetChore
    let style: Style
    let height: CGFloat
    /// Not due yet: says when its turn comes and leaves out the check.
    var isComingUp = false

    var body: some View {
        HStack(spacing: 10) {
            Link(destination: AppRoute.chore(chore.id).url) {
                HStack(spacing: 10) {
                    if !dynamicTypeSize.isAccessibilitySize { icon }
                    text
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("\(chore.title), \(isComingUp ? chore.nextTurn : chore.spokenFacts)")

            if chore.progress == .justDone {
                WidgetUndoButton(chore: chore, targetHeight: height)
            }
            if !isComingUp {
                WidgetCheck(chore: chore, size: style == .compact ? 23 : 26, targetHeight: height)
            }
        }
        .frame(height: height)
    }

    @ViewBuilder private var icon: some View {
        switch style {
        case .compact:
            ChoreGlyph(
                iconSymbol: chore.icon(on: surface),
                color: surface.isMonochrome ? theme.primaryInk : theme.roomInk(for: chore.room),
                size: 18
            )
        case .regular:
            WidgetDial(chore: chore, size: 30)
        }
    }

    @ViewBuilder private var text: some View {
        switch style {
        case .compact where isComingUp:
            singleLine(ending: chore.capitalizedNextTurn)
        case .compact where chore.progress == .justDone:
            singleLine(ending: nil)
        case .compact:
            // Whose turn it is and how long it takes give way to the title.
            ViewThatFits(in: .horizontal) {
                if chore.ownerName != nil {
                    singleLine(ending: chore.extent)
                }
                singleLine(ending: chore.duration)
                singleLine(ending: nil)
            }
        case .regular:
            VStack(alignment: .leading, spacing: 1) {
                WidgetChoreTitle(chore: chore, style: .body)
                if isComingUp {
                    detail("\(chore.capitalizedNextTurn) · \(chore.extent)")
                } else {
                    WidgetFacts(chore: chore, showsDue: chore.isDue || chore.isDone)
                }
            }
        }
    }

    private func singleLine(ending: String?) -> some View {
        HStack(spacing: 8) {
            WidgetChoreTitle(chore: chore, style: .body)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let ending {
                detail(ending).fixedSize()
            }
        }
    }

    private func detail(_ text: String) -> some View {
        Text(text)
            .themeFont(.caption, in: theme)
            .foregroundStyle(theme.secondaryInk)
            .lineLimit(1)
    }
}
