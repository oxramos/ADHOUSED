import Foundation
import SwiftData

/// Moving a chore to another time without doing it.
public extension TaskActionService {
    /// Stops reminders for a while, for one chore or for everything.
    static func pauseReminders(
        scope: PauseScope,
        durationMinutes: Int,
        in context: ModelContext,
        now: Date = .now
    ) throws {
        let end = now.addingTimeInterval(Double(max(5, durationMinutes)) * 60)
        switch scope {
        case .singleTask(let choreID):
            try update(choreID, in: context, now: now) { $0.pausedUntil = end }
        case .entireHousehold:
            guard let home = try home(in: context) else { return }
            try save(in: context) {
                home.awayPauseUntil = end
                home.noteEdit(at: now)
            }
            awaitableReconcileAndReloadWidgets(in: context, now: now)
        }
    }

    /// Takes a chore off the list until a date, or puts it back when there is none.
    static func pauseSingleTaskUntil(
        taskID: UUID,
        resumeDate: Date?,
        in context: ModelContext,
        now: Date = .now
    ) throws {
        try update(taskID, in: context, now: now) { chore in
            chore.pausedUntil = resumeDate
            chore.deferredUntilDate = resumeDate.flatMap { $0 > now ? $0 : nil }
        }
    }

    /// "Not today": the chore comes back tomorrow morning. How often that happened is counted, so the app can suggest
    /// a schedule that fits better.
    static func deferTaskToTomorrow(
        taskID: UUID,
        reasonTag: String,
        byMemberID memberID: UUID?,
        in context: ModelContext,
        now: Date = .now,
        calendar: Calendar = .current
    ) throws {
        try snoozeTask(
            taskID: taskID,
            preset: .tomorrowMorning,
            reasonTag: reasonTag,
            byMemberID: memberID,
            in: context,
            now: now,
            calendar: calendar
        )
    }

    /// Postpones a chore to one of the usual times.
    static func snoozeTask(
        taskID: UUID,
        preset: SnoozePreset,
        reasonTag: String = "Snoozed",
        byMemberID memberID: UUID? = nil,
        in context: ModelContext,
        now: Date = .now,
        calendar: Calendar = .current
    ) throws {
        let returnsAt = resolveSnoozeDate(preset, household: try home(in: context), now: now, calendar: calendar)
        try update(taskID, in: context, now: now) { chore in
            chore.deferredUntilDate = returnsAt
            chore.pausedUntil = returnsAt
            chore.deferralCount += 1
            context.insert(DeferralEvent(
                taskID: chore.id,
                householdID: chore.householdID,
                deferredAt: now,
                deferredByMemberID: memberID ?? ADHOUSEDPreferences.shared.activeMemberID,
                reasonTag: reasonTag
            ))
        }
    }

    /// "Not this time": the chore counts as taken care of until it's due again, but nobody did it.
    static func skipCurrentOccurrence(
        taskID: UUID,
        in context: ModelContext,
        now: Date = .now
    ) throws {
        try update(taskID, in: context, now: now) { chore in
            chore.freshnessAnchorDate = now
            chore.clearPostponement()
            chore.release()
        }
    }

    /// Hides a chore everywhere without losing its history, or brings it back.
    static func setArchived(
        _ isArchived: Bool,
        taskID: UUID,
        in context: ModelContext,
        now: Date = .now
    ) throws {
        try update(taskID, in: context, now: now) { $0.isArchived = isArchived }
        FocusTimerController.shared.reconcile(in: context)
    }

    // MARK: Taking it back

    /// The parts of a chore that postponing, pausing, skipping or taking it changes, kept so that can be undone.
    struct ScheduleSnapshot: Sendable {
        public let choreID: UUID
        let takenAt: Date
        let deferredUntilDate: Date?
        let pausedUntil: Date?
        let freshnessAnchorDate: Date?
        let deferralCount: Int
        let claimedByMemberID: UUID?
        let claimedExpiresAt: Date?

        public init(of chore: ChoreTask, takenAt: Date = .now) {
            choreID = chore.id
            self.takenAt = takenAt
            deferredUntilDate = chore.deferredUntilDate
            pausedUntil = chore.pausedUntil
            freshnessAnchorDate = chore.freshnessAnchorDate
            deferralCount = chore.deferralCount
            claimedByMemberID = chore.claimedByMemberID
            claimedExpiresAt = chore.claimedExpiresAt
        }
    }

    /// Puts a chore back to where the snapshot has it, and removes the postponements noted since.
    static func restoreSchedule(
        _ snapshot: ScheduleSnapshot,
        in context: ModelContext,
        now: Date = .now
    ) throws {
        let (choreID, takenAt) = (snapshot.choreID, snapshot.takenAt)
        try update(choreID, in: context, now: now) { chore in
            chore.deferredUntilDate = snapshot.deferredUntilDate
            chore.pausedUntil = snapshot.pausedUntil
            chore.freshnessAnchorDate = snapshot.freshnessAnchorDate
            chore.deferralCount = snapshot.deferralCount
            chore.claimedByMemberID = snapshot.claimedByMemberID
            chore.claimedExpiresAt = snapshot.claimedExpiresAt
            let since = FetchDescriptor<DeferralEvent>(
                predicate: #Predicate { $0.taskID == choreID && $0.deferredAt >= takenAt }
            )
            for postponement in try context.fetch(since) { context.delete(postponement) }
        }
    }

    /// Changes one chore, if it still exists, and lets everything else catch up.
    private static func update(
        _ choreID: UUID,
        in context: ModelContext,
        now: Date,
        _ change: (ChoreTask) throws -> Void
    ) throws {
        guard let chore = try chore(choreID, in: context) else { return }
        try save(in: context) {
            try change(chore)
            chore.noteEdit(at: now)
        }
        awaitableReconcileAndReloadWidgets(in: context, now: now)
    }
}
