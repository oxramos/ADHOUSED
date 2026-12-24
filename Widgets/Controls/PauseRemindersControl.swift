import ADHOUSEDCore
import SwiftUI
import WidgetKit

/// Quiets every chore reminder for a few hours, and shows when they come back.
struct PauseRemindersControl: ControlWidget {
    static let kind = "ADHOUSEDPauseRemindersControl"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind, provider: ControlStatusProvider()) { status in
            ControlWidgetToggle(
                "Pause reminders",
                isOn: status.remindersReturn != nil,
                action: SetRemindersPausedIntent()
            ) { isOn in
                Label(
                    isOn ? status.remindersReturn.map { "Back \($0)" } ?? "Paused" : "Reminders on",
                    systemImage: isOn ? "bell.slash.fill" : "bell.fill"
                )
                .controlWidgetActionHint(isOn ? "Pause reminders for 3 hours" : "Turn reminders back on")
            }
            .tint(status.tint)
        }
        .displayName("Pause reminders")
        .description("Pause chore reminders for 3 hours, for everyone in your home.")
    }
}
