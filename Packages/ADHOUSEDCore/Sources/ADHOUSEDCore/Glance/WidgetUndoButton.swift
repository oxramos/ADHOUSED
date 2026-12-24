import AppIntents
import SwiftUI

/// Takes "Done" back, offered where the chore was checked off for as long as that's possible.
struct WidgetUndoButton: View {
    @Environment(\.adhousedTheme) private var theme
    let chore: WidgetChore
    var targetHeight: CGFloat = 44

    var body: some View {
        Button(intent: UndoCompleteTaskIntent(taskIDString: chore.id.uuidString)) {
            Text("Undo")
                .themeFont(.pillLabel, in: theme)
                .foregroundStyle(theme.accentInk)
                .lineLimit(1)
                .fixedSize()
                .frame(minWidth: 44, minHeight: targetHeight, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Undo \(chore.title)")
    }
}

/// A chore that was just checked off, with "Undo" in the place of its facts so that nothing around it moves.
struct WidgetJustDoneText: View {
    let chore: WidgetChore
    let titleStyle: ThemeTextStyle
    let lineLimit: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetChoreTitle(chore: chore, style: titleStyle, lineLimit: lineLimit)
            WidgetUndoButton(chore: chore)
                // The target reaches past the word without taking up any room.
                .padding(.vertical, -13)
        }
    }
}
