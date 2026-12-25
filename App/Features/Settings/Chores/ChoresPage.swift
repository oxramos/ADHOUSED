import ADHOUSEDCore
import SwiftUI

/// How chores are worked through, and where to find more of them.
struct ChoresPage: View {
    let home: HouseholdSnapshot
    @Environment(AppSession.self) private var session
    @Environment(ADHOUSEDPreferences.self) private var preferences

    var body: some View {
        @Bindable var preferences = preferences
        let archivedCount = home.archivedChores.count
        SettingsForm {
            SettingsSection("Doing them") {
                SettingsCard {
                    SettingsPickerRow(
                        "Usual timer",
                        detail: "Chores that take less time get a shorter one.",
                        selection: $preferences.defaultTimerMinutes,
                        options: timerLengths,
                        name: FocusTimerFormat.minutes
                    )
                    SettingsToggleRow(
                        "One at a time",
                        detail: "Today shows only the next chore.",
                        isOn: $preferences.quietModeEnabled
                    )
                }
            }
            SettingsSection("Your list") {
                SettingsCard {
                    SettingsButtonRow(
                        "Add from the catalog",
                        detail: "Everyday chores, sorted by room",
                        systemImage: "books.vertical.fill"
                    ) {
                        session.present(.catalog)
                    }
                    SettingsLinkRow(
                        "Archived chores",
                        value: archivedCount == 0 ? "None" : "\(archivedCount)",
                        icon: .symbol("archivebox.fill"),
                        to: .archivedChores
                    )
                }
            }
        }
        .navigationTitle(SettingsPage.chores.title)
    }

    /// A length from version 1 that isn't offered any more stays in the list as long as it's in use.
    private var timerLengths: [Int] {
        Set(ChoreMenu.timerLengths + [preferences.defaultTimerMinutes]).sorted()
    }
}
