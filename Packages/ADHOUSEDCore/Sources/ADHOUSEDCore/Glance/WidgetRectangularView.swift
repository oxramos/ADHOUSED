import SwiftUI

/// The wide Lock Screen widget: the next two chores, or one with its facts.
struct WidgetRectangularView: View {
    @Environment(\.adhousedTheme) private var theme
    let content: WidgetChoresContent

    var body: some View {
        Group {
            switch content.state {
            case .chores(let list) where list.chores.count > 1:
                twoChores(of: list)
            case .chores(let list):
                if let only = list.chores.first {
                    oneChore(only, remindersReturn: list.remindersReturn)
                }
            case .oneChore(let chore):
                oneChore(chore, remindersReturn: nil)
            case .message(let message):
                sentence(message)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func twoChores(of list: WidgetChoreList) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(list.chores.prefix(2)) { chore in
                HStack(spacing: 7) {
                    WidgetCheck(chore: chore, size: 20, targetHeight: 24)
                    WidgetChoreTitle(chore: chore, style: .captionStrong)
                        .privacySensitive()
                }
                .frame(height: 24)
            }
            if let remindersReturn = list.remindersReturn {
                WidgetPauseNote(remindersReturn: remindersReturn, style: .microTag)
            } else {
                Text(list.summary)
                    .themeFont(.microTag, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                    .lineLimit(1)
                    .contentTransition(.numericText(value: Double(list.leftCount)))
                    .invalidatableContent()
            }
        }
    }

    private func oneChore(_ chore: WidgetChore, remindersReturn: String?) -> some View {
        HStack(spacing: 9) {
            WidgetCheck(chore: chore, size: 30)
            VStack(alignment: .leading, spacing: 1) {
                WidgetChoreTitle(chore: chore, style: .subheadlineStrong, lineLimit: 2)
                    .privacySensitive()
                if let remindersReturn {
                    WidgetPauseNote(remindersReturn: remindersReturn, style: .microTag)
                } else {
                    WidgetFacts(chore: chore, style: .microTag)
                }
            }
        }
    }

    private func sentence(_ message: WidgetMessage) -> some View {
        HStack(spacing: 9) {
            WidgetMessageBadge(message: message, size: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(message.title)
                    .themeFont(.subheadlineStrong, in: theme)
                    .foregroundStyle(theme.primaryInk)
                    .lineLimit(2)
                    .layoutPriority(1)
                if let detail = message.detail {
                    Text(detail)
                        .themeFont(.microTag, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                        .lineLimit(2)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
