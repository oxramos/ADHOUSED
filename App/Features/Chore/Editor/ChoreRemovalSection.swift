import ADHOUSEDCore
import SwiftUI

/// Two ways to be done with a chore for good. Archiving comes first, because nothing is lost.
struct ChoreRemovalSection: View {
    let title: String
    let onArchive: () -> Void
    let onDelete: () -> Void
    @State private var isAskingToDelete = false
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        SettingsCard {
            SettingsButtonRow(
                "Archive this chore",
                detail: "Puts it away and keeps its history. It can come back any time.",
                systemImage: "archivebox",
                action: onArchive
            )
            Button { isAskingToDelete = true } label: {
                SettingsRowLayout("Delete this chore", icon: .symbol("trash"), titleColor: theme.urgentInk)
            }
            .buttonStyle(.pressableRow)
            .choreDeletionDialog(for: title, isPresented: $isAskingToDelete, onDelete: onDelete, onArchive: onArchive)
        }
    }
}
