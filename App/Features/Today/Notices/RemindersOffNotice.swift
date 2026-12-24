import ADHOUSEDCore
import SwiftData
import SwiftUI

/// iOS keeps reminders from getting through, although some chores want them.
struct RemindersOffNotice: View {
    let obstacle: ReminderObstacle
    let permissions: PermissionStatus
    let onClose: () -> Void
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL

    var body: some View {
        NoticeCard(
            systemImage: obstacle.systemImage,
            title: obstacle == .notificationsOff ? "Reminders are off for ADHOUSED" : obstacle.title,
            message: obstacle.message,
            onDismiss: onClose
        ) {
            Button(obstacle.fix.buttonTitle, action: fix)
                .buttonStyle(.ad(.secondary, size: .small))
        }
    }

    private func fix() {
        if let settings = obstacle.fix.settingsURL {
            openURL(settings)
            return
        }
        Task {
            await permissions.requestNotifications()
            // Reminders that couldn't be scheduled before can be now.
            TaskActionService.awaitableReconcileAndReloadWidgets(in: modelContext)
        }
    }
}
