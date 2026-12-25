import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Whether reminders get through, when they may arrive, and how the three styles differ.
struct RemindersPage: View {
    let home: HouseholdSnapshot

    var body: some View {
        SettingsForm {
            ReminderReachCard(home: home)
            if let household = home.household { DaytimeSection(household: household) }
            DeliverySection()
            if let household = home.household { WeeklySummarySection(household: household) }
            ReminderStylesSection()
        }
        .navigationTitle(SettingsPage.reminders.title)
    }
}

private struct DaytimeSection: View {
    let household: Household
    @Environment(AppSession.self) private var session
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        let hours = DaytimeHours(household)
        SettingsSection("Daytime", note: note) {
            SettingsCard {
                SettingsTimeRow(
                    "Starts",
                    minutes: minutes(\.start, savedTo: \.awakeStartMinutes),
                    in: 0...(hours.end - DaytimeHours.shortest)
                )
                SettingsTimeRow(
                    "Ends",
                    minutes: minutes(\.end, savedTo: \.awakeEndMinutes),
                    in: (hours.start + DaytimeHours.shortest)...TimeOfDay.latest
                )
            }
        }
    }

    private var note: String {
        "Reminders only arrive between these times. Alarms ring at the time you picked, even at night."
            + (preferences.sharesHome ? " Everyone in this home has the same hours." : "")
    }

    private func minutes(
        _ shown: KeyPath<DaytimeHours, Int>,
        savedTo stored: ReferenceWritableKeyPath<Household, Int>
    ) -> Binding<Int> {
        Binding {
            DaytimeHours(household)[keyPath: shown]
        } set: { minutes in
            session.changeHome(household, in: modelContext) { $0[keyPath: stored] = minutes }
        }
    }
}

private struct DeliverySection: View {
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(PermissionStatus.self) private var permissions

    var body: some View {
        @Bindable var preferences = preferences
        SettingsSection("How they arrive") {
            SettingsCard {
                SettingsToggleRow(
                    "Combine reminders",
                    detail: "Chores due around the same time share one notification.",
                    isOn: $preferences.groupsNearbyReminders
                )
                SettingsToggleRow(
                    "Badge on the app icon",
                    detail: permissions.allowsBadge
                        ? "Shows how many chores are due today."
                        : "Badges for ADHOUSED are turned off in iOS Settings.",
                    isOn: $preferences.showsBadge
                )
                SettingsLinkRow(
                    "Quieter during a Focus",
                    detail: "Hide gentle reminders while you work",
                    to: .focusFilter
                )
            }
        }
    }
}

private struct ReminderStylesSection: View {
    var body: some View {
        SettingsSection("Three ways to be reminded", note: "You choose one for each chore.") {
            SettingsCard {
                ForEach(ReminderIntensityTier.allCases) { style in
                    SettingsRowLayout(style.title, detail: style.explanation, icon: .symbol(style.symbolName))
                        .accessibilityElement(children: .combine)
                }
            }
        }
    }
}
