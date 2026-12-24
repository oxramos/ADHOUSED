import ADHOUSEDCore
import Foundation
import SwiftData

extension AppSession {
    /// Puts another chore on the card. Once every other one had its turn there, they start over, so the button never
    /// runs out of suggestions.
    func suggestSomethingElse(than chore: ChoreTask, from due: [ChoreItem]) {
        let others = due.map(\.id).filter { $0 != chore.id }
        if passedOver.isSuperset(of: others) { passedOver.subtract(others) }
        passOver(chore)
    }

    /// Leaves a few chores for today and gives the rest a day of its own.
    func startFresh(in context: ModelContext) {
        let preferences = ADHOUSEDPreferences.shared
        let quietBefore = preferences.freshStartDismissedUntil
        attempt {
            let result = try TaskActionService.performFreshStart(
                maxPerDay: TodayNotice.freshStartKeeps,
                in: context
            )
            HapticsEngine.shared.playMechanicalTap()
            hideFreshStart()
            offerUndo("\(ChorePhrase.chores(result.spreadTaskCount)) moved to the next days", systemImage: "calendar") {
                preferences.freshStartDismissedUntil = quietBefore
                self.attempt { try TaskActionService.revertFreshStart(result, in: context) }
            }
        }
    }

    /// Doesn't offer a fresh start again for a few days.
    func hideFreshStart() {
        ADHOUSEDPreferences.shared.freshStartDismissedUntil = Calendar.current.date(byAdding: .day, value: 3, to: .now)
    }

    /// Stops all reminders until then.
    func pauseReminders(until end: Date, in context: ModelContext) {
        attempt {
            try TaskActionService.pauseReminders(
                scope: .entireHousehold,
                durationMinutes: Int((end.timeIntervalSinceNow / 60).rounded(.up)),
                in: context
            )
            HapticsEngine.shared.playMechanicalTap()
            offerUndo("Reminders are quiet until \(BreakPhrase.moment(end))", systemImage: "bell.slash.fill") {
                self.attempt { try TaskActionService.clearAwayPause(in: context) }
            }
        }
    }
}
