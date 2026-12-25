import ADHOUSEDCore
import SwiftUI

/// The top bar: who is using this iPhone, what Today shows, how quiet reminders are, and Settings.
struct TodayToolbar: ToolbarContent {
    let home: HouseholdSnapshot
    /// Filters and reminders are pointless without any chores.
    var hasChores = true
    let onOpenSettings: () -> Void

    var body: some ToolbarContent {
        if home.isShared {
            ToolbarItem(placement: .topBarLeading) {
                PersonMenu(home: home)
            }
            // The avatar is round and colorful enough to need no glass around it.
            .sharedBackgroundVisibility(.hidden)
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            if hasChores {
                TodayFilterMenu(home: home)
                ReminderMenu(home: home)
            }
            Button("Settings", systemImage: "gearshape", action: onOpenSettings)
        }
    }
}
