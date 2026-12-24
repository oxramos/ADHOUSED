import ADHOUSEDCore
import SwiftUI
import WidgetKit

/// Opens the app ready to type a chore.
struct AddChoreControl: ControlWidget {
    static let kind = "ADHOUSEDAddChoreControl"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: OpenScreenIntent(.addChore)) {
                Label("Add a chore", systemImage: "plus")
                    .controlWidgetActionHint("Add a chore")
            }
            .tint(WidgetLook.current.controlTint)
        }
        .displayName("Add a chore")
        .description("Open ADHOUSED ready to add a chore.")
    }
}
