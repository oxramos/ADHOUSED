import ADHOUSEDCore
import SwiftUI
import WidgetKit

/// Starts a timer for whatever is up next without opening the app, and stops the one that's running.
struct TimerControl: ControlWidget {
    static let kind = "ADHOUSEDTimerControl"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind, provider: ControlStatusProvider()) { status in
            ControlWidgetToggle(
                "Chore timer",
                isOn: status.timerChore != nil,
                action: SetTimerRunningIntent()
            ) { isOn in
                Label(
                    (isOn ? status.timerChore : nil) ?? status.upNext ?? "Nothing due",
                    systemImage: isOn ? "stop.fill" : "timer"
                )
                .privacySensitive()
                .controlWidgetActionHint(isOn ? "Start a chore timer" : "Stop the timer")
            }
            .tint(status.tint)
        }
        .displayName("Chore timer")
        .description("Start a timer for what's up next, or stop the one that's running.")
    }
}
