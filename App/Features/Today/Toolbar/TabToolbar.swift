import ADHOUSEDCore
import SwiftUI

/// The top bar of the tabs next to Today: who is using this iPhone, and Settings, in the same places as there.
struct TabToolbar: ToolbarContent {
    let home: HouseholdSnapshot
    @Environment(AppSession.self) private var session

    var body: some ToolbarContent {
        if home.isShared {
            ToolbarItem(placement: .topBarLeading) {
                PersonMenu(home: home)
            }
            // The avatar is round and colorful enough to need no glass around it.
            .sharedBackgroundVisibility(.hidden)
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button("Settings", systemImage: "gearshape") { session.present(.settings(nil)) }
        }
    }
}
