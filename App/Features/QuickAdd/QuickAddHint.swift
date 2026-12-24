import ADHOUSEDCore
import SwiftUI

/// The line under the field: an example, then the name the chore will get, or that the home already has it.
struct QuickAddHint: View {
    let entry: QuickAddEntry
    let namesake: ChoreTask?
    let onOpen: (ChoreTask) -> Void
    let onBringBack: (ChoreTask) -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        if let namesake {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) {
                    notice(for: namesake).fixedSize()
                    button(for: namesake)
                }
                VStack(alignment: .leading, spacing: 0) {
                    notice(for: namesake)
                    button(for: namesake)
                }
            }
            // The button brings its own margins.
            .padding(.vertical, -8)
        } else {
            Text(entry.isEmpty || !entry.isRenamed ? "For example: \(Self.example)" : "Adds “\(entry.draft.title)”")
                .themeFont(.caption, in: theme)
                .foregroundStyle(theme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    static let example = "Vacuum the stairs every week, 15 min"

    private func notice(for chore: ChoreTask) -> some View {
        StatusLabel(
            chore.isArchived ? "You archived this one" : "You already have this one",
            systemImage: chore.isArchived ? "archivebox" : "checkmark.circle",
            color: theme.primaryInk
        )
    }

    @ViewBuilder
    private func button(for chore: ChoreTask) -> some View {
        if chore.isArchived {
            Button("Bring it back") { onBringBack(chore) }
                .buttonStyle(.ad(.quiet, size: .small))
        } else {
            Button("Open it") { onOpen(chore) }
                .buttonStyle(.ad(.quiet, size: .small))
        }
    }
}
