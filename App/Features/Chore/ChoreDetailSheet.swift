import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Everything about one chore: do it, start it, see how it's set up and how it has gone so far.
struct ChoreDetailSheet: View {
    let chore: ChoreTask
    let home: HouseholdSnapshot
    @State private var openEditor: ChoreEditorSection?
    /// Set once deleting is confirmed. The chore goes when the sheet has closed.
    @State private var doomedChoreID: UUID?
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    var body: some View {
        // Compared by identity, because a chore that someone else deleted can't be asked for its id.
        let item = home.chores.first { $0.chore === chore }
        NavigationStack {
            SettingsForm {
                if let item {
                    ChoreDetails(item: item, home: home) { openEditor = $0 }
                }
            }
            .revealsTitle(item?.chore.title ?? "")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
                if let item {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button("Edit") { openEditor = .essentials }
                        ChoreDetailMenu(title: item.chore.title, onArchive: archive, onDelete: delete)
                    }
                }
            }
        }
        .undoToast()
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.medium, .large])
        .sheet(item: $openEditor) { section in
            ChoreEditorSheet(chore: chore, draft: nil, home: home, startingAt: section)
                .presentationBackground(theme.canvasBackground)
                .presentationDragIndicator(.visible)
                .tint(theme.accentPrimary)
                .saveFailureAlert()
        }
        .onChange(of: item == nil, initial: true) { _, isGone in
            if isGone { dismiss() }
        }
        .onDisappear {
            if let doomedChoreID { session.deleteForGood(doomedChoreID, in: modelContext) }
        }
    }

    private func archive() {
        session.archive(chore, in: modelContext)
        dismiss()
    }

    private func delete() {
        doomedChoreID = chore.id
        session.dismissUndo()
        dismiss()
    }
}

/// The parts of the sheet, from what's needed most to what's needed least.
private struct ChoreDetails: View {
    let item: ChoreItem
    let home: HouseholdSnapshot
    let openEditor: (ChoreEditorSection) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ChoreDetailHeader(item: item, home: home)
            ChoreDetailActions(item: item, home: home)
        }
        ChoreStepsSection(steps: item.chore.timerSteps) { openEditor(.steps) }
        ChoreSetupSection(item: item, home: home, openEditor: openEditor)
        ChoreHistorySection(chore: item.chore, home: home)
    }
}

/// What is rarely needed and shouldn't be tapped by accident.
private struct ChoreDetailMenu: View {
    let title: String
    let onArchive: () -> Void
    let onDelete: () -> Void
    @State private var isAskingToDelete = false

    var body: some View {
        Menu("More", systemImage: "ellipsis") {
            Button("Archive", systemImage: "archivebox", action: onArchive)
            Button("Delete", systemImage: "trash", role: .destructive) { isAskingToDelete = true }
        }
        .choreDeletionDialog(for: title, isPresented: $isAskingToDelete, onDelete: onDelete, onArchive: onArchive)
    }
}
