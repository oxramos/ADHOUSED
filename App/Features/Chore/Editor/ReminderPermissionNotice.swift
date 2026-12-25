import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Says when iOS keeps this kind of reminder from getting through, and offers to put it right. Empty when all is well.
struct ReminderPermissionNotice: View {
    let style: ReminderIntensityTier
    @State private var permissions = PermissionStatus()
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(spacing: 0) {
            if let obstacle {
                NoticeCard(systemImage: obstacle.systemImage, title: obstacle.title, message: obstacle.message) {
                    Button(obstacle.fix.buttonTitle) { carryOut(obstacle.fix) }
                        .buttonStyle(.ad(.secondary, size: .small))
                }
                .padding(.top, 8)
                .transition(.opacity)
            }
        }
        .animation(.snappy, value: obstacle)
        // iOS doesn't announce permission changes, so they're read again after every trip to iOS Settings.
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { Task { await permissions.refresh() } }
        }
    }

    /// The first thing in the way of this style. Only gentle reminders wait for a summary, and only the others use
    /// the Lock Screen card.
    private var obstacle: ReminderObstacle? {
        let isGentle = style == .gentlePings
        return permissions
            .obstacles(for: [style], liveActivity: isGentle ? .off : preferences.liveActivityMode)
            .first { isGentle || $0 != .heldForSummary }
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
            // Reminders of other chores that couldn't be scheduled before can be now.
            TaskActionService.awaitableReconcileAndReloadWidgets(in: modelContext)
        }
    }
}
