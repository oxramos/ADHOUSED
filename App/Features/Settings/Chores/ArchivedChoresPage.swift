import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Chores that were put away. They come back with one tap, or go for good.
struct ArchivedChoresPage: View {
    let home: HouseholdSnapshot
    @Environment(AppSession.self) private var session
    @Environment(\.modelContext) private var modelContext
    @Environment(\.adhousedTheme) private var theme
    @State private var choreToDelete: ArchivedChore?

    var body: some View {
        let archived = home.archivedChores.filter(\.stillExists)
        let chores = archived
            .map { ArchivedChore($0, now: home.now) }
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        List {
            ForEach(chores) { chore in
                ArchivedChoreRow(chore: chore) {
                    guard let original = archived.first(where: { $0.id == chore.id }) else { return }
                    session.bringBack(original, in: modelContext)
                }
                .swipeActions {
                    // Without the destructive role, which would take the row away before the question is answered.
                    Button("Delete", systemImage: "trash") { choreToDelete = chore }
                        .tint(theme.urgentColor)
                }
                .themedListRow()
            }
            if chores.isEmpty { emptyState } else { hint }
        }
        .themedList()
        .contentMargins(.top, 12, for: .scrollContent)
        .animation(.snappy, value: chores.map(\.id))
        .navigationTitle("Archived chores")
        .alert(
            "Delete it for good?",
            isPresented: Binding { choreToDelete != nil } set: { if !$0 { choreToDelete = nil } },
            presenting: choreToDelete
        ) { chore in
            Button("Delete", role: .destructive) { session.deleteForGood(chore.id, in: modelContext) }
            Button("Keep it", role: .cancel) {}
        } message: { chore in
            Text("\(chore.title) and everything you did for it will be gone. This can't be undone.")
        }
    }

    private var emptyState: some View {
        EmptyStateView(
            systemImage: "archivebox",
            title: "Nothing archived",
            message: "Chores you archive wait here, with their history, until you bring them back."
        )
        .themedListRow()
    }

    private var hint: some View {
        Text("Swipe a chore to the left to delete it for good.")
            .themeFont(.caption, in: theme)
            .foregroundStyle(theme.secondaryInk)
            .themedListRow(top: 8)
            // VoiceOver offers the same thing as an action of each row.
            .accessibilityHidden(true)
    }
}

/// What a row says about an archived chore. It's a copy, so the row can still be drawn while it slides away after the
/// chore itself was deleted.
private struct ArchivedChore: Identifiable {
    let id: UUID
    let title: String
    let iconSymbol: String
    let room: RoomCategory
    let facts: [String]

    init(_ chore: ChoreTask, now: Date) {
        id = chore.id
        title = chore.title
        iconSymbol = chore.iconSymbol
        room = chore.room
        facts = [ChorePhrase.schedule(for: chore), ChorePhrase.lastDone(chore.lastCompletedAt, now: now)]
    }
}

private struct ArchivedChoreRow: View {
    let chore: ArchivedChore
    let onBringBack: () -> Void
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        RowOrColumn(columnSpacing: 8) {
            // At the largest sizes the words come first.
            if !dynamicTypeSize.isAccessibilitySize {
                ChoreIconBadgeView(iconSymbol: chore.iconSymbol, tint: theme.roomInk(for: chore.room), size: 40)
            }
            VStack(alignment: .leading, spacing: 3) {
                SalientText(chore.title, style: .bodyStrong)
                MetaLine(chore.facts)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button("Bring back", action: onBringBack)
                .buttonStyle(.ad(.secondary, size: .small))
                .accessibilityLabel("Bring back \(chore.title)")
        }
        .adCard(padding: 12, compact: true)
    }
}
