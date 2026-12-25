import ADHOUSEDCore
import SwiftUI
import WidgetKit

/// Names the next chore and opens it.
struct WhatsNextControl: ControlWidget {
    static let kind = "ADHOUSEDWhatsNextControl"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind, provider: ControlStatusProvider()) { status in
            ControlWidgetButton(action: OpenScreenIntent(.upNext)) {
                Label(status.upNext ?? "Nothing due", systemImage: "checklist")
                    .privacySensitive()
                    .controlWidgetActionHint("Open what's next")
            }
            .tint(status.tint)
        }
        .displayName("What's next")
        .description("See the next chore and open it.")
    }
}
