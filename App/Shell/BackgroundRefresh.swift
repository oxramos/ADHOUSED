import ADHOUSEDCore
import BackgroundTasks
import SwiftUI

/// Wakes the app when something changes by itself, like a new day or the end of a pause. That way the Lock Screen is
/// right and reminders keep coming, also for someone who hasn't opened the app in a while.
@MainActor
enum BackgroundRefresh {
    /// Info.plist lists the same one.
    nonisolated static let identifier = "\(Bundle.main.bundleIdentifier ?? "com.oxramos.adhoused").refresh"

    /// Asks for a turn after the next change. The system decides when exactly.
    static func schedule() {
        guard let context = try? IntentHome.open(),
              let nextChange = ReminderCoordinator.shared.nextChange(in: context) else { return }
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = nextChange
        // It fails when someone switched off background refresh. The app catches up when it's opened.
        try? BGTaskScheduler.shared.submit(request)
    }

    static func run() async {
        guard let context = try? IntentHome.open() else { return }
        await ReminderCoordinator.shared.reconcileAll(in: context)
        schedule()
    }
}
