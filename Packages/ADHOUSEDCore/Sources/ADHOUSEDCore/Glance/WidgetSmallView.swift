import SwiftUI

/// One chore on the small widget: what's up next, or the one someone picked.
struct WidgetSmallView: View {
    @Environment(\.widgetSurface) private var surface
    @Environment(\.adhousedTheme) private var theme
    let chore: WidgetChore
    /// When paused reminders start again.
    var remindersReturn: String?
    /// For a chore that stays on the widget all the time.
    var showsLastDone = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 0) {
                WidgetDial(chore: chore, size: 40)
                Spacer(minLength: 8)
                WidgetCheck(chore: chore, size: isDistant ? 40 : 36)
            }
            text
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
    }

    private var isDistant: Bool { surface == .distant }

    @ViewBuilder private var text: some View {
        if chore.progress == .justDone {
            WidgetJustDoneText(chore: chore, titleStyle: titleStyle, lineLimit: Self.titleLineLimit)
        } else if remindersReturn != nil || showsLastDone {
            ViewThatFits(in: .vertical) {
                VStack(alignment: .leading, spacing: 2) {
                    title
                    facts
                    note
                }
                VStack(alignment: .leading, spacing: 2) {
                    title
                    if remindersReturn == nil { facts } else { note }
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                title
                facts
            }
        }
    }

    private static let titleLineLimit = 3

    private var titleStyle: ThemeTextStyle { isDistant ? .sectionTitle : .cardTitle }

    private var title: some View {
        WidgetChoreTitle(chore: chore, style: titleStyle, lineLimit: Self.titleLineLimit)
    }

    private var facts: some View {
        WidgetFacts(chore: chore, style: isDistant ? .body : .caption)
    }

    @ViewBuilder private var note: some View {
        if let remindersReturn {
            WidgetPauseNote(remindersReturn: remindersReturn)
        } else if chore.progress == .open {
            Text(chore.lastDone)
                .themeFont(.caption, in: theme)
                .foregroundStyle(theme.secondaryInk)
                .lineLimit(1)
        }
    }
}
