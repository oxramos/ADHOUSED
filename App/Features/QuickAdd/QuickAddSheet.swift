import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Catches a chore before the thought is gone. One line and Return is enough, and the field is ready for the next one.
struct QuickAddSheet: View {
    let home: HouseholdSnapshot

    @Environment(AppSession.self) private var session
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var entry: QuickAddEntry
    /// Newest first.
    @State private var added: [AddedChore] = []
    /// A line that was left in the field, offered once more the next time.
    @AppStorage("quickAddUnfinishedLine") private var unfinishedLine = ""
    @State private var heights = SheetHeights()
    @FocusState private var isTyping: Bool

    init(home: HouseholdSnapshot, initialText: String?) {
        self.home = home
        entry = QuickAddEntry(initialText ?? "", in: home)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                content
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 14)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heights.content = $0 }
            }
            .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { heights.navigationBar = $0 }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaBar(edge: .bottom, spacing: 0) {
                QuickAddBar(entry: entry, onUse: use, onAdd: addTyped)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heights.bottomBar = $0 }
            }
            .navigationTitle("New chore")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { closeButton }
        }
        .fitsSheet(to: heights)
        .adhousedAnimation(.snappy, value: entry.draft, reduceMotion: reduceMotion)
        .onAppear { isTyping = true }
        .onChange(of: entry.text) { before, text in
            if let lines = QuickAddLines.finished(in: text, before: before) { finish(lines) }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active, !entry.isEmpty { unfinishedLine = entry.text }
        }
        .onDisappear {
            unfinishedLine = entry.text
            offerUndo()
        }
    }

    // MARK: - Content

    private var content: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                QuickAddField(text: line, draft: entry.draft, isTyping: $isTyping, onSubmit: addTyped)
                QuickAddHint(entry: entry, namesake: namesake, onOpen: open, onBringBack: bringBack)
                    .padding(.horizontal, 4)
            }
            if entry.isEmpty {
                starts
            } else {
                QuickAddDetails(entry: $entry, home: home, onMoreOptions: showMoreOptions)
                if dynamicTypeSize.isAccessibilitySize {
                    QuickAddSuggestions(templates: entry.suggestions, onUse: use)
                }
            }
            if !added.isEmpty {
                JustAddedList(chores: added, onUndo: undo)
                    .padding(.top, 8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Other ways in, for when nothing comes to mind.
    private var starts: some View {
        ChipFlow {
            if !unfinishedLine.isEmpty {
                ChipButton(unfinishedLine, systemImage: "arrow.uturn.backward", action: finishLastLine)
                    .accessibilityLabel("Go on with \(unfinishedLine)")
            }
            ChipButton("Pick from the catalog", systemImage: "square.grid.2x2") { session.present(.catalog) }
            ChipButton("More options", systemImage: "slider.horizontal.3", action: showMoreOptions)
        }
    }

    @ToolbarContentBuilder
    private var closeButton: some ToolbarContent {
        // Once something was added there's nothing left to cancel.
        if added.isEmpty {
            ToolbarItem(placement: .cancellationAction) {
                Button(role: .close) { dismiss() }
            }
        } else {
            ToolbarItem(placement: .confirmationAction) {
                Button(role: .confirm, action: addLastAndClose)
            }
        }
    }

    // MARK: - Typing

    private var line: Binding<String> {
        Binding {
            entry.text
        } set: { text in
            // Fields also report their text when nothing was typed.
            if text != entry.text { entry.type(text, in: home) }
        }
    }

    /// The chore in the home that already has this name.
    private var namesake: ChoreTask? {
        guard let id = entry.namesakeID else { return nil }
        return home.item(for: id)?.chore ?? home.archivedChores.first { $0.id == id }
    }

    private func use(_ template: StarterChoreTemplate) {
        HapticsEngine.shared.playMechanicalTap()
        entry.use(template, in: home)
        isTyping = true
    }

    private func finishLastLine() {
        entry.type(unfinishedLine, in: home)
        unfinishedLine = ""
        isTyping = true
    }

    // MARK: - Adding

    /// Return was pressed, or several lines were pasted and each of them is a chore.
    private func finish(_ lines: [String]) {
        guard lines.count > 1 else {
            entry.type(lines.first ?? "", in: home)
            addTyped()
            return
        }
        var rest = lines[...]
        while let next = rest.first, add(QuickAddEntry(next, in: home)) { rest.removeFirst() }
        // What couldn't be saved stays in the field.
        entry = QuickAddEntry(rest.joined(separator: ", "), in: home)
    }

    private func addTyped() {
        if !entry.isEmpty { _ = add(entry) }
    }

    /// Adds a chore and makes room for the next one. Returns whether it was saved.
    private func add(_ entry: QuickAddEntry) -> Bool {
        var isSaved = false
        session.attempt {
            let chore = try ChoreBuilder.add(entry.draft, to: home, in: modelContext)
            confirm(AddedChore(chore, from: entry))
            isSaved = true
        }
        return isSaved
    }

    private func bringBack(_ chore: ChoreTask) {
        session.attempt {
            try TaskActionService.setArchived(false, taskID: chore.id, in: modelContext)
            confirm(AddedChore(chore, from: entry, wasArchived: true))
        }
    }

    private func confirm(_ chore: AddedChore) {
        HapticsEngine.shared.playMechanicalTap()
        if unfinishedLine == chore.entry.text { unfinishedLine = "" }
        withAnimation(reduceMotion ? nil : .snappy) {
            added.insert(chore, at: 0)
            entry = QuickAddEntry()
        }
        isTyping = true
        AccessibilityNotification.Announcement("\(chore.title) added").post()
    }

    private func undo(_ chore: AddedChore) {
        session.attempt {
            try AddedChore.undo([chore], in: modelContext)
            HapticsEngine.shared.playUndoRewind()
            withAnimation(reduceMotion ? nil : .snappy) {
                added.removeAll { $0.id == chore.id }
                // Often there's just a typo to fix, so the words come back.
                if entry.isEmpty { entry = chore.entry }
            }
        }
    }

    // MARK: - Leaving

    /// A check mark promises that everything is kept, including a line that's still in the field.
    private func addLastAndClose() {
        if entry.isEmpty || add(entry) { dismiss() }
    }

    private func open(_ chore: ChoreTask) {
        entry = QuickAddEntry()
        session.present(.choreDetail(chore))
    }

    private func showMoreOptions() {
        let draft = entry.isEmpty ? nil : entry.draft
        // The words move on to the editor.
        entry = QuickAddEntry()
        session.present(.newChore(draft))
    }

    /// Everything that was added can be taken back once more after the sheet has closed.
    private func offerUndo() {
        guard let latest = added.first else { return }
        let (chores, session, context) = (added, session, modelContext)
        let subject = chores.count == 1 ? latest.title : ChorePhrase.chores(chores.count)
        session.offerUndo("\(subject) added", systemImage: "plus.circle.fill") {
            session.attempt { try AddedChore.undo(chores, in: context) }
        }
    }
}
