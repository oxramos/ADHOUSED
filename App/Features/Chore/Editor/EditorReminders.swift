import ADHOUSEDCore
import SwiftUI

/// Whether and how the chore reminds people while it's due.
struct EditorReminders: View {
    @Binding var reminders: ChoreDraft.Reminders
    /// Chores without a deadline don't send reminders of their own.
    let isFlexible: Bool
    @Environment(ADHOUSEDPreferences.self) private var preferences

    var body: some View {
        if isFlexible {
            SettingsToggleRow("Mention it in the weekly summary", detail: summaryDetail, isOn: $reminders.isOn)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                SettingsToggleRow("Remind me while it's due", isOn: $reminders.isOn.animation(.snappy))
                if reminders.isOn {
                    choices.transition(.opacity)
                }
            }
        }
    }

    private var summaryDetail: String {
        preferences.openChoresDigestConfig.isEnabled
            ? "Chores without a deadline don't send reminders of their own."
            : "The weekly summary is turned off in Settings, under \(SettingsPage.reminders.title)."
    }

    // MARK: How

    private var choices: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(ReminderIntensityTier.allCases) { style in
                EditorChoiceRow(
                    title: style.title,
                    explanation: style.explanation,
                    systemImage: style.symbolName,
                    isChosen: reminders.style == style
                ) {
                    reminders.style = style
                }
                .padding(.horizontal, 16)
            }
            if reminders.style == .stickyLiveActivity, preferences.liveActivityMode == .off {
                SettingsNote("The Lock Screen card is turned off in Settings, under \(SettingsPage.lockScreen.title).")
                    .padding(.vertical, 6)
            }
            if reminders.style == .cutoffSystemAlarm {
                SettingsTimeRow("Alarm at", minutes: $reminders.alarmMinutes, in: 0...TimeOfDay.latest)
            }
            SettingsPickerRow(
                "Remind me",
                selection: $reminders.intervalMinutes,
                options: intervals,
                name: ChoreDraft.reminderInterval
            )
            ReminderPermissionNotice(style: reminders.style)
                .padding(.horizontal, 16)
        }
    }

    /// 30 minutes to 4 hours. Anything else a chore was set to stays available.
    private var intervals: [Int] {
        Set([30, 60, 90, 120, 180, 240, reminders.intervalMinutes]).sorted()
    }
}
