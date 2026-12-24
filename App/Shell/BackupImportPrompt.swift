import ADHOUSEDCore
import SwiftData
import SwiftUI

/// A household file someone opened with ADHOUSED, waiting for them to say what to do with it.
struct IncomingBackup: Identifiable {
    let url: URL
    var id: URL { url }
}

/// Asks before merging a file into the household, and says how it went.
struct BackupImportPrompt: ViewModifier {
    @Binding var backup: IncomingBackup?
    @Environment(\.modelContext) private var modelContext
    @State private var outcome: String?

    func body(content: Content) -> some View {
        content
            .alert(
                "Add this file to your household?",
                isPresented: Binding(get: { backup != nil }, set: { if !$0 { backup = nil } }),
                presenting: backup
            ) { backup in
                Button("Add") { load(backup) }
                Button("Cancel", role: .cancel) {}
            } message: { backup in
                Text("Chores in \(backup.url.lastPathComponent) are merged with yours. If a chore is in both, the most recently edited version wins.")
            }
            .alert(
                outcome ?? "",
                isPresented: Binding(get: { outcome != nil }, set: { if !$0 { outcome = nil } })
            ) {
                Button("OK") {}
            }
    }

    private func load(_ backup: IncomingBackup) {
        let hasAccess = backup.url.startAccessingSecurityScopedResource()
        defer { if hasAccess { backup.url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: backup.url)
            try HouseholdCloudSyncService.shared.importHouseholdJSON(data, in: modelContext)
            ADHOUSEDPreferences.shared.hasCompletedOnboarding = true
            Task { await ReminderCoordinator.shared.reconcileAll(in: modelContext) }
            outcome = "Household file added"
        } catch {
            outcome = "That file couldn't be read as an ADHOUSED household."
        }
    }
}
