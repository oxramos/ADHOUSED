import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Chores to pick from, room by room, and as many at once as someone likes.
struct CatalogSheet: View {
    let home: HouseholdSnapshot

    @Environment(AppSession.self) private var session
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var query = ""
    @State private var filter = CatalogFilter.all
    @State private var selection = CatalogSelection()
    /// Written in after a search came up empty. They're added with the rest, not kept in the catalog.
    @State private var typed: [StarterChoreTemplate] = []
    @State private var lastDone = InitialFreshnessSeed.autoStagger
    @State private var assignment = AssignmentMode.anyone
    @State private var draft: TemplateDraft?
    @State private var isCopyingChore = false
    @State private var isSearching = false
    @FocusState private var isTyping: Bool

    var body: some View {
        let standings = CatalogStandings(home: home)
        let picked = selection.chosen(from: allTemplates).filter(standings.isAvailable)

        NavigationStack {
            list(standings)
                // Inside the bar's area, so the toast never covers the add button.
                .undoToast()
                .safeAreaBar(edge: .bottom, spacing: 0) {
                    if !picked.isEmpty { addBar(for: picked) }
                }
                // The bar has plain text in it, which a soft edge would leave on top of whatever scrolls by.
                .scrollEdgeEffectStyle(.hard, for: .bottom)
                .navigationTitle("Catalog")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .close) { dismiss() }
                    }
                }
                .navigationDestination(item: $draft) { draft in
                    TemplateEditor(draft) { session.saveTemplate($0, in: modelContext) }
                }
                .navigationDestination(isPresented: $isCopyingChore) {
                    CopyChoreList(home: home)
                }
        }
        .animation(.snappy, value: selection)
        // A swipe down shouldn't throw away what was just picked. The close button still does.
        .interactiveDismissDisabled(!picked.isEmpty)
    }

    private var allTemplates: [StarterChoreTemplate] {
        typed + preferences.customCatalogTemplates + StarterCatalog.allTemplates
    }

    private var searchText: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - List

    private func list(_ standings: CatalogStandings) -> some View {
        let sections = sections
        // Large chips take too much of the screen to stay in place, so they scroll away with the list.
        let isLarge = dynamicTypeSize.isAccessibilitySize

        return List {
            if isLarge, searchText.isEmpty {
                CatalogFilterBar(filter: $filter)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
            ForEach(sections) { section in
                if let title = section.title {
                    SectionHeading(title).themedListRow(top: 21, bottom: 3)
                }
                ForEach(section.templates) { row(for: $0, standings) }
            }
            if sections.isEmpty {
                emptyState.themedListRow()
            } else if !searchText.isEmpty {
                if !isListed(searchText, in: sections) {
                    addTypedButton.buttonStyle(.ad(.quiet, expands: true)).themedListRow(top: 12)
                }
            } else if filter == .yours {
                swipeHint.themedListRow()
                VStack { templateButtons }.themedListRow(top: 12)
            }
        }
        .themedList()
        .safeAreaBar(edge: .top, spacing: 0) {
            if !isLarge, searchText.isEmpty { CatalogFilterBar(filter: $filter) }
        }
        .scrollDismissesKeyboard(.immediately)
        .searchable(
            text: $query,
            isPresented: $isSearching,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Search chores"
        )
        .searchFocused($isTyping)
    }

    private struct ListSection: Identifiable {
        let title: String?
        let templates: [StarterChoreTemplate]
        var id: String { title ?? "" }
    }

    private var sections: [ListSection] {
        let sections: [ListSection]
        if !searchText.isEmpty {
            sections = [ListSection(title: nil, templates: StarterCatalog.search(searchText, in: allTemplates))]
        } else {
            switch filter {
            case .all:
                let rooms = RoomCategory.allCases.map { room in
                    ListSection(title: room.title, templates: StarterCatalog.allTemplates.filter { $0.room == room })
                }
                sections = [
                    ListSection(title: "Typed in", templates: typed),
                    ListSection(title: "Yours", templates: preferences.customCatalogTemplates)
                ] + rooms
            case .yours:
                sections = [ListSection(title: nil, templates: preferences.customCatalogTemplates)]
            case .room(let room):
                sections = [ListSection(title: nil, templates: allTemplates.filter { $0.room == room })]
            }
        }
        return sections.filter { !$0.templates.isEmpty }
    }

    private func isListed(_ name: String, in sections: [ListSection]) -> Bool {
        let key = QuickAddParser.nameKey(name)
        return sections.contains { $0.templates.contains { QuickAddParser.nameKey($0.title) == key } }
    }

    @ViewBuilder
    private func row(for template: StarterChoreTemplate, _ standings: CatalogStandings) -> some View {
        let row = CatalogRow(
            template: template,
            standing: standings.standing(of: template),
            isPicked: selection.contains(template),
            weekdays: $selection[weekdaysFor: template]
        ) {
            HapticsEngine.shared.playMechanicalTap()
            selection.toggle(template)
        } onBringBack: { chore in
            session.bringBack(chore, in: modelContext)
        }

        if preferences.customCatalogTemplates.contains(where: { $0.id == template.id }) {
            row
                .swipeActions {
                    deleteButton(for: template)
                    editButton(for: template).tint(theme.accentPrimary)
                }
                .contextMenu {
                    editButton(for: template)
                    deleteButton(for: template)
                }
                .themedListRow()
        } else {
            row.themedListRow()
        }
    }

    private func editButton(for template: StarterChoreTemplate) -> some View {
        Button("Edit", systemImage: "pencil") { draft = TemplateDraft(template: template, isNew: false) }
    }

    private func deleteButton(for template: StarterChoreTemplate) -> some View {
        Button("Delete", systemImage: "trash", role: .destructive) {
            session.removeTemplate(template, in: modelContext)
        }
    }

    /// Hidden from VoiceOver, which announces the actions of a row by itself.
    private var swipeHint: some View {
        Text("Swipe a chore to the left to edit or delete it.")
            .themeFont(.caption, in: theme)
            .foregroundStyle(theme.secondaryInk)
            .accessibilityHidden(true)
    }

    // MARK: - Nothing here

    @ViewBuilder
    private var emptyState: some View {
        if searchText.isEmpty {
            EmptyStateView(
                systemImage: "bookmark",
                title: "Nothing saved yet",
                message: "Keep chores here that you add now and then, like packing for a trip."
            ) {
                VStack { templateButtons }
            }
        } else {
            EmptyStateView(
                systemImage: "magnifyingglass",
                title: "Not in the catalog",
                message: "Add it yourself, and it joins the others you pick."
            ) {
                addTypedButton.buttonStyle(.ad(.secondary))
            }
        }
    }

    @ViewBuilder
    private var templateButtons: some View {
        if !home.chores.isEmpty {
            Button("Save one of your chores") { isCopyingChore = true }
                .buttonStyle(.ad(.secondary))
        }
        Button("Write a new one") {
            draft = TemplateDraft(template: StarterChoreTemplate(typed: ""), isNew: true)
        }
        .buttonStyle(.ad(.quiet))
    }

    private var addTypedButton: some View {
        Button("Add “\(searchText)”") {
            let template = StarterChoreTemplate(typed: searchText)
            typed.append(template)
            selection.toggle(template)
            query = ""
            filter = .all
            isSearching = false
        }
    }

    // MARK: - Adding

    private func addBar(for picked: [StarterChoreTemplate]) -> some View {
        CatalogAddBar(
            count: picked.count,
            isShared: home.isShared,
            showsOptions: !isTyping,
            lastDone: $lastDone,
            assignment: $assignment
        ) {
            if session.addChores(picked, lastDone: lastDone, assignment: assignment, in: modelContext) { dismiss() }
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}
