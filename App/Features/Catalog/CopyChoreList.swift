import ADHOUSEDCore
import SwiftData
import SwiftUI

/// The home's chores, to keep one in the catalog under "Yours".
struct CopyChoreList: View {
    let home: HouseholdSnapshot
    @Environment(AppSession.self) private var session
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let kept = Set(preferences.customCatalogTemplates.map { QuickAddParser.nameKey($0.title) })
        let chores = home.chores.map(\.chore)
            .filter { $0.stillExists && !kept.contains(QuickAddParser.nameKey($0.title)) }
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }

        List {
            if chores.isEmpty {
                EmptyStateView(
                    systemImage: "bookmark.fill",
                    title: "All saved",
                    message: "Every chore in your home is already in the catalog under Yours."
                )
                .themedListRow()
            } else {
                Text("It stays in the catalog, ready to be added again with the same details.")
                    .themeFont(.body, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                    .themedListRow(top: 12, bottom: 8)
                ForEach(chores) { chore in
                    row(for: chore).themedListRow()
                }
            }
        }
        .themedList()
        .navigationTitle("Save a chore")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(for chore: ChoreTask) -> some View {
        Button {
            session.saveTemplate(StarterChoreTemplate(copying: chore), in: modelContext)
            dismiss()
        } label: {
            HStack(spacing: 14) {
                ChoreIconBadgeView(iconSymbol: chore.iconSymbol, tint: theme.roomInk(for: chore.room), size: 40)
                VStack(alignment: .leading, spacing: 3) {
                    SalientText(chore.title, style: .bodyStrong)
                    MetaLine([chore.room.title, ChorePhrase.schedule(for: chore)])
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .adCard(padding: 12, compact: true)
        }
        .buttonStyle(.pressableRow)
    }
}
