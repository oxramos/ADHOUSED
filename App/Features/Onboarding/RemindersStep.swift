import ADHOUSEDCore
import SwiftUI

/// How reminders work and when they may come. Allowing them is the last thing asked, once it's clear what for.
struct RemindersStep: View {
    /// Minutes after midnight.
    @Binding var dayStart: Int
    @Binding var dayEnd: Int
    let onContinue: () -> Void

    @State private var permissions = PermissionStatus()
    @State private var isAsking = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    var body: some View {
        OnboardingPage(
            step: .reminders,
            title: "Reminders your way",
            message: "Every chore gets one of these. You can switch it any time.",
            main: main,
            other: canAsk ? OnboardingAction(title: "Not now", isEnabled: !isAsking, perform: onContinue) : nil,
            status: permissions.notifications == .allowed ? "Reminders are on" : nil
        ) {
            SettingsCard {
                ForEach(ReminderIntensityTier.allCases) { style in
                    SettingsRowLayout(style.title, detail: style.explanation, icon: .symbol(style.symbolName))
                        .accessibilityElement(children: .combine)
                }
            }
            SettingsSection("Your day", note: "Reminders stay quiet outside these hours.") {
                SettingsCard {
                    SettingsTimeRow("Starts", minutes: $dayStart, in: 0...(dayEnd - DaytimeHours.shortest))
                    SettingsTimeRow("Ends", minutes: $dayEnd, in: (dayStart + DaytimeHours.shortest)...TimeOfDay.latest)
                }
            }
            if permissions.notifications == .denied { deniedNotice }
        }
        .task(id: scenePhase) {
            // They may have changed it in iOS Settings and come back.
            if scenePhase == .active { await permissions.refresh() }
        }
    }

    /// iOS shows its question only once, so asking again would do nothing.
    private var canAsk: Bool {
        permissions.notifications == nil || permissions.notifications == .notAsked
    }

    private var main: OnboardingAction {
        canAsk
            ? OnboardingAction(title: "Turn on reminders", isEnabled: !isAsking, perform: turnOn)
            : OnboardingAction(title: "Continue", perform: onContinue)
    }

    private var deniedNotice: some View {
        let obstacle = ReminderObstacle.notificationsOff
        return NoticeCard(systemImage: obstacle.systemImage, title: obstacle.title, message: obstacle.message) {
            Button(obstacle.fix.buttonTitle) {
                if let settings = obstacle.fix.settingsURL { openURL(settings) }
            }
            .buttonStyle(.ad(.secondary, size: .small))
        }
    }

    private func turnOn() {
        isAsking = true
        Task {
            // Whatever the answer is, it was an answer. Settings says how to change it later.
            await permissions.requestNotifications()
            isAsking = false
            onContinue()
        }
    }
}
