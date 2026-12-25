import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Changes to when a chore is due or whose it is. Every one of them can be undone.
extension AppSession {
    func postpone(
        _ chore: ChoreTask,
        to preset: TaskActionService.SnoozePreset,
        reason: String? = nil,
        household: Household?,
        in context: ModelContext
    ) {
        let returns = TaskActionService.resolveSnoozeDate(preset, household: household)
        change(chore, message: "\(chore.title) is back \(ChorePhrase.moment(returns))", systemImage: "moon.zzz.fill", in: context) {
            try TaskActionService.snoozeTask(
                taskID: chore.id,
                preset: preset,
                reasonTag: reason ?? "Snoozed",
                byMemberID: ADHOUSEDPreferences.shared.activeMemberID,
                in: context
            )
        }
    }

    func pause(_ chore: ChoreTask, until date: Date, in context: ModelContext) {
        change(chore, message: "\(chore.title) is back \(ChorePhrase.moment(date))", systemImage: "pause.circle.fill", in: context) {
            try TaskActionService.pauseSingleTaskUntil(taskID: chore.id, resumeDate: date, in: context)
        }
    }

    func resume(_ chore: ChoreTask, in context: ModelContext) {
        change(chore, message: "\(chore.title) is back on", systemImage: "play.circle.fill", in: context) {
            try TaskActionService.pauseSingleTaskUntil(taskID: chore.id, resumeDate: nil, in: context)
        }
    }

    func skip(_ chore: ChoreTask, in context: ModelContext) {
        change(chore, message: "Skipped \(chore.title) this time", systemImage: "forward.end.fill", in: context) {
            try TaskActionService.skipCurrentOccurrence(taskID: chore.id, in: context)
        }
    }

    /// Takes a flexible chore for the active member, or puts it back for anyone.
    func toggleClaim(_ chore: ChoreTask, in context: ModelContext) {
        let memberID = ADHOUSEDPreferences.shared.activeMemberID
        let isReturning = chore.isClaimed(by: memberID)
        change(
            chore,
            message: isReturning ? "\(chore.title) is open to anyone" : "\(chore.title) is yours",
            systemImage: "hand.raised.fill",
            in: context
        ) {
            _ = try TaskActionService.toggleTaskClaim(taskID: chore.id, byMemberID: memberID, in: context)
        }
    }

    func archive(_ chore: ChoreTask, in context: ModelContext) {
        let choreID = chore.id
        attempt {
            try TaskActionService.setArchived(true, taskID: choreID, in: context)
            offerUndo("\(chore.title) archived", systemImage: "archivebox.fill") {
                self.attempt { try TaskActionService.setArchived(false, taskID: choreID, in: context) }
            }
        }
    }

    private func change(
        _ chore: ChoreTask,
        message: String,
        systemImage: String,
        in context: ModelContext,
        _ action: () throws -> Void
    ) {
        let before = TaskActionService.ScheduleSnapshot(of: chore)
        attempt {
            try action()
            HapticsEngine.shared.playMechanicalTap()
            offerUndo(message, systemImage: systemImage) {
                self.attempt { try TaskActionService.restoreSchedule(before, in: context) }
            }
        }
    }
}
