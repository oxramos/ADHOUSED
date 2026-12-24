import ADHOUSEDCore
import SwiftUI

/// When this iPhone last exchanged changes with the others, and what to do if that didn't work.
struct SyncCard: View {
    let lastSyncedAt: Date?
    let isSyncing: Bool
    /// False while this iPhone is offline or can't use iCloud. The notice at the top of the screen says why.
    let isPossible: Bool
    let problem: String?
    let onSync: () -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        RowOrColumn(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .themeFont(.bodyStrong, in: theme)
                    .foregroundStyle(theme.primaryInk)
                if let problem, isPossible, !isSyncing {
                    Label(problem, systemImage: "exclamationmark.icloud.fill")
                        .themeFont(.caption, in: theme)
                        .foregroundStyle(theme.primaryInk)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(problem == nil ? "Sync now" : "Try again", action: onSync)
                .buttonStyle(.ad(.secondary, size: .small))
                .disabled(isSyncing || !isPossible)
        }
        .adCard()
    }

    private var title: String {
        if isSyncing { return "Syncing" }
        guard let lastSyncedAt else { return "Not synced yet" }
        guard lastSyncedAt.timeIntervalSinceNow < -60 else { return "Synced just now" }
        return "Synced \(lastSyncedAt.formatted(.relative(presentation: .named)))"
    }
}
