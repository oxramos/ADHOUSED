import Foundation
import SwiftData

/// Spreading a pile of due chores over the coming days.
public extension TaskActionService {
    struct FreshStartSnapshotItem: Codable, Equatable, Sendable {
        public let taskID: UUID
        public let previousFreshnessAnchorDate: Date?
        public let previousDeferredUntilDate: Date?
        public let previousPausedUntil: Date?
        public let previousDeferralCount: Int
    }

    struct FreshStartResult: Codable, Equatable, Sendable {
        public let items: [FreshStartSnapshotItem]
        public let spreadTaskCount: Int
    }

    /// Keeps the most pressing chores for today and gives every other due one a day of its own, a few per day.
    /// Chores with an alarm stay today when `keepAlarmTierToday` is true, because those can't wait. What someone else
    /// has to do isn't touched.
    @discardableResult
    static func performFreshStart(
        maxPerDay: Int = 2,
        keepAlarmTierToday: Bool = true,
        in context: ModelContext,
        preferences: ADHOUSEDPreferences = .shared,
        now: Date = .now,
        calendar: Calendar = .current
    ) throws -> FreshStartResult {
        let perDay = max(1, maxPerDay)
        let dayStart = try home(in: context)?.awakeStartMinutes ?? Household.usualDayStart
        let people = try people(in: context).map(\.id)
        let memberID = people.first { $0 == preferences.activeMemberID } ?? people.first
        let due = FreshnessCalculator.sortedByUrgency(
            tasks: try context.fetch(FetchDescriptor<ChoreTask>()),
            forMemberID: memberID,
            now: now,
            calendar: calendar
        )
        .filter { chore, snapshot in
            snapshot.isActionableToday && !chore.hasActiveUndoGraceWindow(at: now)
                && (people.count < 2 || chore.isActionable(forMemberID: memberID, at: now))
        }
        .map(\.task)

        var keptToday = 0
        let waiting = due.filter { chore in
            let staysToday = keptToday < perDay || (keepAlarmTierToday && chore.intensityTier == .cutoffSystemAlarm)
            if staysToday { keptToday += 1 }
            return !staysToday
        }
        let items = waiting.map { chore in
            FreshStartSnapshotItem(
                taskID: chore.id,
                previousFreshnessAnchorDate: chore.freshnessAnchorDate,
                previousDeferredUntilDate: chore.deferredUntilDate,
                previousPausedUntil: chore.pausedUntil,
                previousDeferralCount: chore.deferralCount
            )
        }

        if !waiting.isEmpty {
            try save(in: context) {
                for (index, chore) in waiting.enumerated() {
                    let returnsAt = calendar.time(atMinute: dayStart, index / perDay + 1, after: now)
                    chore.clearPostponement()
                    // Also keeps a chore with a long interval from coming up a few days before it's due.
                    chore.deferredUntilDate = returnsAt
                    if chore.scheduleMode == .rollingFromLastDone {
                        chore.freshnessAnchorDate = calendar.date(byAdding: .day, value: -chore.intervalDays, to: returnsAt)
                    } else {
                        chore.pausedUntil = returnsAt
                    }
                    chore.noteEdit(at: now)
                }
            }
            awaitableReconcileAndReloadWidgets(in: context, now: now)
        }
        return FreshStartResult(items: items, spreadTaskCount: items.count)
    }

    /// Puts the chores back where they were before the fresh start.
    static func revertFreshStart(
        _ result: FreshStartResult,
        in context: ModelContext,
        now: Date = .now
    ) throws {
        try save(in: context) {
            for item in result.items {
                guard let chore = try chore(item.taskID, in: context) else { continue }
                chore.freshnessAnchorDate = item.previousFreshnessAnchorDate
                chore.deferredUntilDate = item.previousDeferredUntilDate
                chore.pausedUntil = item.previousPausedUntil
                chore.deferralCount = item.previousDeferralCount
                chore.noteEdit(at: now)
            }
        }
        awaitableReconcileAndReloadWidgets(in: context, now: now)
    }
}
