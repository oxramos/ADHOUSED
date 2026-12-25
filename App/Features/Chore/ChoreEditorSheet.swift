import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Writes a new chore or changes one. What matters most is open, the rest is folded into rows that show what
/// they're set to. Nothing changes until it's saved.
struct ChoreEditorSheet: View {
    private let chore: ChoreTask?
    private let home: HouseholdSnapshot
    private let firstSection: ChoreEditorSection
    /// The draft as it was when editing began.
    @State private var original: ChoreDraft
    @State private var draft: ChoreDraft
    /// A new chore takes its icon and room from its name until someone picks their own.
    @State private var hasOwnIcon: Bool
    @State private var hasOwnRoom: Bool
    @State private var isPickingIcon = false
    @State private var isAskingToDiscard = false
    /// Set once deleting is confirmed. The chore goes when the sheet has closed.
    @State private var doomedChoreID: UUID?
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    /// - Parameters:
    ///   - chore: The chore to change, or `nil` for a new one.
    ///   - typed: What a new chore starts with.
    init(
        chore: ChoreTask?,
        draft typed: QuickAddDraft?,
        home: HouseholdSnapshot,
        startingAt firstSection: ChoreEditorSection = .essentials
    ) {
        self.chore = chore
        self.home = home
        self.firstSection = firstSection
        let start = if let chore, chore.isPart(of: home) {
            ChoreDraft(chore: chore, home: home)
        } else {
            ChoreDraft(typed ?? QuickAddDraft(), home: home)
        }
        original = start
        draft = start
        hasOwnIcon = chore != nil
        hasOwnRoom = chore != nil || typed?.stated.contains(.room) == true
    }

    var body: some View {
        NavigationStack {
            ChoreEditorForm(
                draft: $draft,
                hasOwnRoom: $hasOwnRoom,
                home: home,
                outlook: draft.outlook(for: liveChore, changedFrom: liveChore == nil ? nil : original, now: home.now),
                isNew: chore == nil,
                firstSection: firstSection,
                pickIcon: { isPickingIcon = true }
            ) {
                if let liveChore {
                    ChoreRemovalSection(title: liveChore.title, onArchive: archive, onDelete: delete)
                }
            }
            .navigationTitle(chore == nil ? "New chore" : "Edit chore")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { closeButton }
                ToolbarItem(placement: .confirmationAction) {
                    Button(chore == nil ? "Add chore" : "Save", role: .confirm, action: save)
                        .disabled(!draft.hasTitle)
                }
            }
        }
        .interactiveDismissDisabled(hasSomethingToLose)
        .sheet(isPresented: $isPickingIcon) {
            IconPickerSheet(selection: draft.iconSymbol, title: draft.title, room: draft.room) { symbol in
                hasOwnIcon = true
                draft.iconSymbol = symbol
            }
            .presentationBackground(theme.canvasBackground)
            .presentationDragIndicator(.visible)
            .tint(theme.accentPrimary)
        }
        .onChange(of: draft.title) {
            if !hasOwnIcon || !hasOwnRoom { draft.followTitle(keepingIcon: hasOwnIcon, keepingRoom: hasOwnRoom) }
        }
        .onChange(of: chore != nil && liveChore == nil, initial: true) { _, isGone in
            if isGone { dismiss() }
        }
        .onDisappear {
            if let doomedChoreID { session.deleteForGood(doomedChoreID, in: modelContext) }
        }
    }

    /// The chore being changed, for as long as nobody deletes it elsewhere.
    private var liveChore: ChoreTask? {
        chore.flatMap { $0.isPart(of: home) ? $0 : nil }
    }

    // MARK: Leaving

    private var closeButton: some View {
        Button(role: .close) {
            if hasSomethingToLose { isAskingToDiscard = true } else { dismiss() }
        }
        .confirmationDialog(
            chore == nil ? "Leave without adding this chore?" : "Leave without saving your changes?",
            isPresented: $isAskingToDiscard,
            titleVisibility: .visible
        ) {
            Button(chore == nil ? "Don't add it" : "Discard changes", role: .destructive) { dismiss() }
            Button("Keep editing", role: .cancel) {}
        }
    }

    private var hasSomethingToLose: Bool {
        doomedChoreID == nil && (draft.hasChanges(from: original) || (chore == nil && draft.hasTitle))
    }

    private func save() {
        let isSaved = if let liveChore {
            !draft.hasChanges(from: original)
                || session.saveEdit(draft, of: liveChore, from: original, in: modelContext)
        } else {
            session.saveNewChore(draft, in: modelContext)
        }
        if isSaved { dismiss() }
    }

    // MARK: Removing

    /// Closes the details below the editor as well.
    private func archive() {
        guard let liveChore else { return }
        if draft.hasTitle, draft.hasChanges(from: original) {
            session.saveEdit(draft, of: liveChore, from: original, in: modelContext)
        }
        session.archive(liveChore, in: modelContext)
        session.sheet = nil
    }

    private func delete() {
        doomedChoreID = liveChore?.id
        session.dismissUndo()
        session.sheet = nil
    }
}

private extension ChoreTask {
    /// Compared by identity, because a chore that was deleted can't be asked for its id.
    func isPart(of home: HouseholdSnapshot) -> Bool {
        home.chores.contains { $0.chore === self } || home.archivedChores.contains { $0 === self }
    }
}
