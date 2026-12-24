import ADHOUSEDCore
import SwiftUI

struct AppSheetContent: View {
    let sheet: AppSheet
    let home: HouseholdSnapshot
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        content
            .presentationBackground(theme.canvasBackground)
            .presentationDragIndicator(.visible)
            .tint(theme.accentPrimary)
            .saveFailureAlert()
    }

    @ViewBuilder
    private var content: some View {
        switch sheet {
        case .quickAdd(let text):
            QuickAddSheet(home: home, initialText: text)
        case .newChore(let draft):
            ChoreEditorSheet(chore: nil, draft: draft, home: home)
        case .editChore(let chore):
            ChoreEditorSheet(chore: chore, draft: nil, home: home)
        case .choreDetail(let chore):
            ChoreDetailSheet(chore: chore, home: home)
        case .notToday(let chore):
            NotTodaySheet(chore: chore, home: home)
        case .helpMeChoose:
            HelpMeChooseSheet(home: home)
        case .checkIn:
            CheckInSheet(home: home)
        case .breaks:
            BreaksSheet(home: home)
        case .catalog:
            CatalogSheet(home: home)
        case .sharing:
            SharingSheet(home: home)
        case .settings(let page):
            SettingsSheet(home: home, initialPage: page)
        }
    }
}
