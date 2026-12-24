import ADHOUSEDCore
import SwiftUI

/// Settings, opened at the top or straight at one page. Every change applies as it's made, so there is nothing to save.
struct SettingsSheet: View {
    private let home: HouseholdSnapshot
    @State private var path: [SettingsDestination]
    @State private var permissions = PermissionStatus()
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    init(home: HouseholdSnapshot, initialPage: SettingsPage?) {
        self.home = home
        path = initialPage.map { [.page($0)] } ?? []
    }

    var body: some View {
        NavigationStack(path: $path) {
            SettingsOverview(home: home)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { closeButton }
                }
                .navigationDestination(for: SettingsDestination.self) { destination in
                    SettingsScreen(destination: destination, home: home)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) { closeButton }
                        }
                }
        }
        .undoToast()
        .environment(permissions)
        .passesSettingsOn()
        // The navigation bar, menus and switches go with the theme, even when custom colors turn a light theme dark.
        .preferredColorScheme(theme.isDark ? .dark : .light)
        .onChange(of: scenePhase, initial: true) { _, phase in
            // iOS doesn't announce permission changes, so they're read again after every trip to iOS Settings.
            if phase == .active { Task { await permissions.refresh() } }
        }
    }

    private var closeButton: some View {
        Button(role: .close) { dismiss() }
    }
}

/// The page behind a row or a link.
private struct SettingsScreen: View {
    let destination: SettingsDestination
    let home: HouseholdSnapshot

    var body: some View {
        switch destination {
        case .page(let page): content(of: page)
        case .fineTune: FineTunePage()
        case .colors: ColorsPage()
        case .appIcon: AppIconPage()
        case .focusFilter: FocusFilterPage()
        case .guide(let guide): PlacementGuidePage(guide: guide)
        case .person(let id): PersonPage(personID: id, home: home)
        case .newPerson: NewPersonPage(home: home)
        case .sharing: SharingContent(home: home).navigationTitle("Share this home")
        case .archivedChores: ArchivedChoresPage(home: home)
        case .startOver: StartOverPage()
        }
    }

    @ViewBuilder
    private func content(of page: SettingsPage) -> some View {
        switch page {
        case .look: LookPage()
        case .reminders: RemindersPage(home: home)
        case .lockScreen: LockScreenPage()
        case .household: HouseholdPage(home: home)
        case .chores: ChoresPage(home: home)
        case .breaks: BreaksContent(home: home).navigationTitle(page.title)
        case .about: AboutPage()
        }
    }
}
