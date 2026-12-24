import ADHOUSEDCore
import SwiftData
import SwiftUI

extension AppSession {
    /// Fits today to the time and energy there is, or goes back to everything that's due.
    func planDay(for capacity: DailyCapacity?, in context: ModelContext) {
        let before = ADHOUSEDPreferences.shared.dailyCapacity
        HapticsEngine.shared.playMechanicalTap()
        setCapacity(capacity, in: context)
        offerUndo(capacity == nil ? "Today's plan is cleared" : "Today's plan is set", systemImage: "sun.max.fill") {
            self.setCapacity(before, in: context)
        }
    }

    private func setCapacity(_ capacity: DailyCapacity?, in context: ModelContext) {
        withAnimation(.snappy) { ADHOUSEDPreferences.shared.dailyCapacity = capacity }
        // Reminders and widgets leave out what can wait.
        TaskActionService.awaitableReconcileAndReloadWidgets(in: context)
    }
}
