import ADHOUSEDCore
import SwiftUI

/// The first page of Settings: every other page with what it's set to now.
struct SettingsOverview: View {
    let home: HouseholdSnapshot
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(PermissionStatus.self) private var permissions

    var body: some View {
        SettingsForm {
            VStack(spacing: 16) {
                SettingsCard {
                    link(to: .look, detail: preferences.themePreset.title)
                    link(to: .reminders, detail: reminders, needsAttention: permissions.blocksReminders)
                    link(to: .lockScreen, detail: liveActivity)
                }
                SettingsCard {
                    link(to: .household, detail: people)
                    link(to: .chores, detail: "Timers run \(FocusTimerFormat.minutes(preferences.defaultTimerMinutes))")
                    link(to: .breaks, detail: breaks)
                }
                SettingsCard {
                    link(to: .about, detail: "Version \(AppVersion.number)")
                }
            }
        }
        .navigationTitle("Settings")
    }

    private func link(to page: SettingsPage, detail: String, needsAttention: Bool = false) -> some View {
        SettingsLinkRow(
            page.title,
            detail: detail,
            icon: .symbol(page.systemImage),
            needsAttention: needsAttention,
            to: .page(page)
        )
    }

    private var reminders: String {
        switch permissions.notifications {
        case .denied: "Turned off in iOS Settings"
        case .notAsked: "Not turned on yet"
        case .allowed, nil: DaytimeHours(home.household).summary
        }
    }

    private var liveActivity: String {
        switch preferences.liveActivityMode {
        case .off: "Live Activity off"
        case .importantOnly: "Live Activity for sticky chores"
        case .allDueToday: "Live Activity for everything due"
        }
    }

    private var people: String {
        let count = home.members.count
        return (home.household?.name ?? "Your home") + ", " + (count > 1 ? "\(count) people" : "just you")
    }

    private var breaks: String {
        if let active = preferences.activeVacationBreak(at: home.now) {
            return BreakPhrase.range(of: active, now: home.now)
        }
        guard let next = preferences.nextUpcomingVacationBreak(at: home.now) else { return "None planned" }
        return "Next one starts \(ChorePhrase.moment(next.startDate, now: home.now))"
    }
}
