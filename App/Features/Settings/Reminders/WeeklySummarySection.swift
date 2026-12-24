import ADHOUSEDCore
import SwiftData
import SwiftUI

/// One notification on a few days a week about all the chores without a due date.
struct WeeklySummarySection: View {
    let household: Household
    @Environment(AppSession.self) private var session
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        let isEnabled = preferences.openChoresDigestConfig.isEnabled
        SettingsSection("Weekly summary", note: note) {
            SettingsCard {
                SettingsToggleRow("Send a summary", detail: isEnabled ? moment : nil, isOn: summary.isEnabled)
                if isEnabled {
                    SetDaysPicker(days: summary.weekdays)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                    // Outside daytime it would only be moved to the next morning.
                    SettingsTimeRow("Time", minutes: minutes, in: daytime.start...daytime.end)
                }
            }
            .animation(.snappy, value: isEnabled)
        }
    }

    private var note: String {
        "Chores to do whenever you can don't send reminders of their own. The summary lists them together."
            + (preferences.sharesHome ? " Everyone in this home shares this setting." : "")
    }

    /// "Every Mon and Thu at 7:00 PM".
    private var moment: String {
        "\(ChorePhrase.weekdays(preferences.openChoresDigestConfig.weekdays)) at \(TimeOfDay.text(minutes.wrappedValue))"
    }

    private var daytime: DaytimeHours { DaytimeHours(household) }

    /// A shared home shares its summary too, so changing it counts as an edit of the home.
    private var summary: Binding<OpenChoresDigestConfig> {
        Binding {
            preferences.openChoresDigestConfig
        } set: { changed in
            session.changeHome(household, in: modelContext) { _ in preferences.openChoresDigestConfig = changed }
        }
    }

    private var minutes: Binding<Int> {
        Binding {
            let summary = preferences.openChoresDigestConfig
            return min(max(daytime.start, summary.hour * 60 + summary.minute), daytime.end)
        } set: { minutes in
            var changed = preferences.openChoresDigestConfig
            changed.hour = minutes / 60
            changed.minute = minutes % 60
            summary.wrappedValue = changed
        }
    }
}
