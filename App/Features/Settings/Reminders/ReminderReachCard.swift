import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Says in one glance whether reminders can reach the person, and fixes whatever is in the way.
struct ReminderReachCard: View {
    let home: HouseholdSnapshot
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(PermissionStatus.self) private var permissions
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL

    var body: some View {
        let styles = home.chores.map(\.chore).filter(\.remindersEnabled).map(\.intensityTier)
        let obstacles = permissions.obstacles(for: Set(styles), liveActivity: preferences.liveActivityMode)
        VStack(alignment: .leading, spacing: 18) {
            if !permissions.blocksReminders {
                ReminderTest()
            }
            ForEach(obstacles) { obstacle in
                let isMain = permissions.blocksReminders && obstacle == obstacles.first
                if !isMain {
                    Divider().overlay(theme.hairline)
                }
                ReminderReachStatus(
                    systemImage: obstacle.systemImage,
                    title: obstacle.title,
                    message: obstacle.message,
                    isMain: isMain
                ) {
                    Button(obstacle.fix.buttonTitle) { carryOut(obstacle.fix) }
                        .buttonStyle(.ad(isMain ? .primary : .secondary, expands: true))
                }
            }
        }
        .adCard(.focused)
        .animation(.snappy, value: obstacles)
        // Hidden for the moment it takes to ask iOS, so it never says one thing and then another.
        .opacity(permissions.notifications == nil ? 0 : 1)
    }

    private func carryOut(_ fix: ReminderObstacle.Fix) {
        if let url = fix.settingsURL {
            openURL(url)
            return
        }
        Task {
            if fix == .askForAlarms {
                await permissions.requestAlarms()
            } else {
                await permissions.requestNotifications()
            }
            // Reminders that couldn't be scheduled before can be now.
            TaskActionService.awaitableReconcileAndReloadWidgets(in: modelContext)
        }
    }
}

/// One finding: a symbol, what it means, and the button that goes with it.
private struct ReminderReachStatus<Action: View>: View {
    let systemImage: String
    let title: String
    let message: String
    /// The thing to look at first gets larger type.
    let isMain: Bool
    @ViewBuilder let action: Action
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            RowOrColumn(alignment: .top) {
                ChoreIconBadgeView(iconSymbol: systemImage, tint: theme.accentInk, size: isMain ? 44 : 34)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .themeFont(isMain ? .sectionTitle : .bodyStrong, in: theme)
                        .foregroundStyle(theme.primaryInk)
                    Text(message)
                        .themeFont(isMain ? .body : .caption, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                        .contentTransition(.opacity)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
            action
        }
    }
}

/// Nothing is in the way, with a test reminder as proof.
private struct ReminderTest: View {
    private enum Progress {
        case ready, onItsWay, failed
    }

    @State private var progress = Progress.ready

    var body: some View {
        ReminderReachStatus(
            systemImage: "bell.and.waves.left.and.right.fill",
            title: "Reminders can reach you",
            message: message,
            isMain: true
        ) {
            Button("Send a test reminder", action: send)
                .buttonStyle(.ad(.secondary, expands: true))
        }
    }

    private var message: String {
        switch progress {
        case .ready: "Notifications are allowed."
        case .onItsWay: "It's on its way. Lock your iPhone to see it there."
        case .failed: "The test couldn't be sent. Wait a moment and try again."
        }
    }

    private func send() {
        HapticsEngine.shared.playMechanicalTap()
        Task {
            let result: Progress
            do {
                try await NagBudgetScheduler.shared.sendTestReminder()
                result = .onItsWay
            } catch {
                result = .failed
            }
            withAnimation(.snappy) { progress = result }
        }
    }
}
