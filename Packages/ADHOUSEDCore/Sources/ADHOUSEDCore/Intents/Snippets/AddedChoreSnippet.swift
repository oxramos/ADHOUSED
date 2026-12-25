#if os(iOS)
import AppIntents
import SwiftUI

/// What Siri understood, and what to do when that isn't right.
struct AddedChoreSnippet: View {
    /// `nil` after adding it was undone.
    let added: AddedChore?
    let name: String
    let look: WidgetLook

    var body: some View {
        SnippetCard(look: look) {
            if let added {
                NewChore(added: added)
                SnippetButtons(mainKind: .secondary) {
                    Button("Show details", intent: OpenChoreIntent(ChoreEntity(added.chore)))
                } other: {
                    Button("Undo", intent: UndoAddChoreIntent(taskIDString: added.chore.id.uuidString))
                        .accessibilityLabel("Undo adding \(name)")
                }
            } else {
                SnippetMessage(message: WidgetMessage(
                    symbol: "arrow.uturn.backward",
                    title: "Taken back",
                    detail: "\(name) isn't on your list.",
                    route: .today
                ))
            }
        }
    }
}

private struct NewChore: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let added: AddedChore

    var body: some View {
        HStack(spacing: 14) {
            if !dynamicTypeSize.isAccessibilitySize {
                WidgetDial(chore: added.chore, size: 60)
            }
            VStack(alignment: .leading, spacing: 3) {
                WidgetChoreTitle(chore: added.chore, style: .title, lineLimit: 2)
                    .minimumScaleFactor(0.8)
                ForEach(added.details, id: \.self) { detail in
                    Text(detail)
                        .themeFont(.body, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
#endif
