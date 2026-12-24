import Foundation
import SwiftData
#if canImport(WidgetKit)
import WidgetKit
#endif

public enum PauseScope: Sendable {
    case singleTask(UUID)
    case entireHousehold
}

@MainActor
public enum TaskActionService {
    /// Duration of the fearless 1-tap inline Undo grace state on Home & Lock Screen widgets.
    public static let widgetUndoGraceSeconds: TimeInterval = 8.0

    @discardableResult
    public static func completeTask(
        taskID: UUID,
        byMemberID memberID: UUID?,
        enableWidgetUndoWindow: Bool,
        sprintSecondsElapsed: Int? = nil,
        in context: ModelContext,
        now: Date = .now
    ) throws -> CompletionRecord? {
        let descriptor = FetchDescriptor<ChoreTask>(predicate: #Predicate { $0.id == taskID })
        guard let task = try context.fetch(descriptor).first else { return nil }

        let effectiveActorID = memberID ?? ADHOUSEDPreferences.shared.activeMemberID ?? task.responsibleMemberID(at: now)

        let record = CompletionRecord(
            taskID: task.id,
            householdID: task.householdID,
            completedAt: now,
            completedByMemberID: effectiveActorID,
            previousLastCompletedAt: task.lastCompletedAt,
            previousLastCompletedByMemberID: task.lastCompletedByMemberID,
            previousTurnIndex: task.currentTurnIndex,
            previousDeferredUntilDate: task.deferredUntilDate,
            previousClaimedByMemberID: task.claimedByMemberID,
            previousClaimedExpiresAt: task.claimedExpiresAt,
            previousDeferralCount: task.deferralCount,
            previousFreshnessAnchorDate: task.freshnessAnchorDate,
            // Finishing a chore anywhere also ends its running timer and keeps the time spent.
            sprintSecondsElapsed: sprintSecondsElapsed ?? FocusTimerController.shared.finish(choreID: task.id, now: now)
        )
        context.insert(record)

        task.lastCompletedAt = now
        task.lastCompletedByMemberID = effectiveActorID
        task.deferredUntilDate = nil
        task.pausedUntil = nil
        task.freshnessAnchorDate = nil
        task.claimedByMemberID = nil
        task.claimedExpiresAt = nil
        task.deferralCount = 0
        task.totalCompletionsCount += 1
        task.updatedAt = now

        // Rotate alternating household turns automatically!
        if task.assignmentMode == .alternating {
            let memberCount = task.assignedMemberIDs.count
            if memberCount > 1 {
                task.currentTurnIndex = (task.currentTurnIndex + 1) % memberCount
            }
        }

        if enableWidgetUndoWindow {
            task.pendingUndoCompletionID = record.id
            task.pendingUndoExpiresAt = now.addingTimeInterval(widgetUndoGraceSeconds)
        } else {
            task.pendingUndoCompletionID = nil
            task.pendingUndoExpiresAt = nil
        }

        try context.save()
        awaitableReconcileAndReloadWidgets(in: context, now: now)
        return record
    }

    /// Logs partial progress ("Did Some"): recharges rolling tasks to ~50% battery (not due today) without rotating
    /// alternating turns or erasing real full-completion attribution; snoozes fixed/flexible tasks to tomorrow without penalty.
    @discardableResult
    public static func completeTaskPartially(
        taskID: UUID,
        byMemberID memberID: UUID?,
        sprintSecondsElapsed: Int? = nil,
        in context: ModelContext,
        now: Date = .now,
        calendar: Calendar = .current
    ) throws -> CompletionRecord? {
        let descriptor = FetchDescriptor<ChoreTask>(predicate: #Predicate { $0.id == taskID })
        guard let task = try context.fetch(descriptor).first else { return nil }

        let effectiveActorID = memberID ?? ADHOUSEDPreferences.shared.activeMemberID ?? task.responsibleMemberID(at: now)
        let record = CompletionRecord(
            taskID: task.id,
            householdID: task.householdID,
            completedAt: now,
            completedByMemberID: effectiveActorID,
            previousLastCompletedAt: task.lastCompletedAt,
            previousLastCompletedByMemberID: task.lastCompletedByMemberID,
            previousTurnIndex: task.currentTurnIndex,
            previousDeferredUntilDate: task.deferredUntilDate,
            previousClaimedByMemberID: task.claimedByMemberID,
            previousClaimedExpiresAt: task.claimedExpiresAt,
            previousDeferralCount: task.deferralCount,
            previousFreshnessAnchorDate: task.freshnessAnchorDate,
            sprintSecondsElapsed: sprintSecondsElapsed ?? FocusTimerController.shared.finish(choreID: task.id, now: now),
            isPartial: true
        )
        context.insert(record)

        switch task.scheduleMode {
        case .rollingFromLastDone:
            let targetDays = max(1.0, task.intervalUnit.approximateDays(count: task.intervalCount))
            let targetSeconds = targetDays * 86_400.0
            task.freshnessAnchorDate = now.addingTimeInterval(-0.5 * targetSeconds)
            if targetDays <= 1.0 {
                let household = try context.fetch(FetchDescriptor<Household>()).first
                let awakeStart = household?.awakeStartMinutes ?? (8 * 60 + 30)
                let startOfToday = calendar.startOfDay(for: now)
                let tomorrowStart = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? now.addingTimeInterval(86_400)
                task.deferredUntilDate = tomorrowStart.addingTimeInterval(Double(awakeStart * 60))
            } else {
                task.deferredUntilDate = nil
            }
            task.pausedUntil = nil

        case .fixedCalendar, .flexibleWhenAble:
            let household = try context.fetch(FetchDescriptor<Household>()).first
            let awakeStart = household?.awakeStartMinutes ?? (8 * 60 + 30)
            let startOfToday = calendar.startOfDay(for: now)
            let tomorrowStart = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? now.addingTimeInterval(86_400)
            let tomorrowAwake = tomorrowStart.addingTimeInterval(Double(awakeStart * 60))
            task.deferredUntilDate = tomorrowAwake
            task.pausedUntil = tomorrowAwake
        }

        task.deferralCount = 0
        task.totalCompletionsCount += 1
        task.pendingUndoCompletionID = nil
        task.pendingUndoExpiresAt = nil
        task.updatedAt = now

        try context.save()
        awaitableReconcileAndReloadWidgets(in: context, now: now)
        return record
    }

    @discardableResult
    public static func undoLastCompletion(
        taskID: UUID,
        explicitCompletionID: UUID? = nil,
        in context: ModelContext,
        now: Date = .now
    ) throws -> Bool {
        let taskDesc = FetchDescriptor<ChoreTask>(predicate: #Predicate { $0.id == taskID })
        guard let task = try context.fetch(taskDesc).first else { return false }

        let targetRecordID = explicitCompletionID ?? task.pendingUndoCompletionID
        let record: CompletionRecord?
        if let targetRecordID {
            let recDesc = FetchDescriptor<CompletionRecord>(predicate: #Predicate { $0.id == targetRecordID })
            record = try context.fetch(recDesc).first
        } else {
            var recentDesc = FetchDescriptor<CompletionRecord>(
                predicate: #Predicate { $0.taskID == taskID },
                sortBy: [SortDescriptor(\.completedAt, order: .reverse)]
            )
            recentDesc.fetchLimit = 1
            record = try context.fetch(recentDesc).first
        }

        guard let record else { return false }

        let recordedAt = record.completedAt
        var laterCompletions = FetchDescriptor<CompletionRecord>(
            predicate: #Predicate { $0.taskID == taskID && $0.completedAt > recordedAt },
            sortBy: [SortDescriptor(\.completedAt)]
        )
        laterCompletions.fetchLimit = 1
        if let next = try context.fetch(laterCompletions).first {
            // The chore's current state comes from a later completion, so only this entry leaves the history.
            next.previousLastCompletedAt = record.previousLastCompletedAt
            next.previousLastCompletedByMemberID = record.previousLastCompletedByMemberID
            task.totalCompletionsCount = max(0, task.totalCompletionsCount - 1)
            task.updatedAt = now
            context.delete(record)
            try context.save()
            awaitableReconcileAndReloadWidgets(in: context, now: now)
            return true
        }

        task.lastCompletedAt = record.previousLastCompletedAt
        task.lastCompletedByMemberID = record.previousLastCompletedByMemberID
        task.currentTurnIndex = record.previousTurnIndex
        task.deferredUntilDate = record.previousDeferredUntilDate
        task.claimedByMemberID = record.previousClaimedByMemberID
        task.claimedExpiresAt = record.previousClaimedExpiresAt
        task.deferralCount = record.previousDeferralCount
        task.freshnessAnchorDate = record.previousFreshnessAnchorDate
        task.totalCompletionsCount = max(0, task.totalCompletionsCount - 1)
        task.pendingUndoCompletionID = nil
        task.pendingUndoExpiresAt = nil
        task.updatedAt = now

        context.delete(record)
        try context.save()
        awaitableReconcileAndReloadWidgets(in: context, now: now)
        return true
    }

    // MARK: - Low-Friction "For Taking" / "I'll Take It" Claiming

    /// Marks an open chore "for taking" by a household member until the end of the current week/cycle (silent — no partner push notification).
    @discardableResult
    public static func claimTaskForTaking(
        taskID: UUID,
        byMemberID memberID: UUID?,
        in context: ModelContext,
        now: Date = .now,
        calendar: Calendar = .current
    ) throws -> Bool {
        let desc = FetchDescriptor<ChoreTask>(predicate: #Predicate { $0.id == taskID })
        guard let task = try context.fetch(desc).first else { return false }

        let resolvedMemberID: UUID?
        if let memberID {
            resolvedMemberID = memberID
        } else if let active = ADHOUSEDPreferences.shared.activeMemberID {
            resolvedMemberID = active
        } else {
            var memberDesc = FetchDescriptor<HouseholdMember>(sortBy: [SortDescriptor(\.sortOrder)])
            memberDesc.fetchLimit = 1
            resolvedMemberID = try context.fetch(memberDesc).first?.id
        }

        guard let actorID = resolvedMemberID else { return false }

        task.claimedByMemberID = actorID
        task.claimedExpiresAt = task.defaultClaimExpirationDate(from: now, calendar: calendar)
        task.updatedAt = now

        try context.save()
        awaitableReconcileAndReloadWidgets(in: context, now: now)
        return true
    }

    /// Releases a claimed chore back into the open "Up for Grabs" pool.
    @discardableResult
    public static func releaseTaskClaim(
        taskID: UUID,
        in context: ModelContext,
        now: Date = .now
    ) throws -> Bool {
        let desc = FetchDescriptor<ChoreTask>(predicate: #Predicate { $0.id == taskID })
        guard let task = try context.fetch(desc).first else { return false }

        task.claimedByMemberID = nil
        task.claimedExpiresAt = nil
        task.updatedAt = now

        try context.save()
        awaitableReconcileAndReloadWidgets(in: context, now: now)
        return true
    }

    /// Toggles "I'll Take It" claim for the specified member (or releases if already claimed by that member).
    @discardableResult
    public static func toggleTaskClaim(
        taskID: UUID,
        byMemberID memberID: UUID?,
        in context: ModelContext,
        now: Date = .now,
        calendar: Calendar = .current
    ) throws -> Bool {
        let desc = FetchDescriptor<ChoreTask>(predicate: #Predicate { $0.id == taskID })
        guard let task = try context.fetch(desc).first else { return false }

        let resolvedMemberID: UUID?
        if let memberID {
            resolvedMemberID = memberID
        } else if let active = ADHOUSEDPreferences.shared.activeMemberID {
            resolvedMemberID = active
        } else {
            var memberDesc = FetchDescriptor<HouseholdMember>(sortBy: [SortDescriptor(\.sortOrder)])
            memberDesc.fetchLimit = 1
            resolvedMemberID = try context.fetch(memberDesc).first?.id
        }

        if let currentClaim = task.activeClaimedByMemberID(at: now),
           currentClaim == resolvedMemberID {
            return try releaseTaskClaim(taskID: taskID, in: context, now: now)
        } else {
            return try claimTaskForTaking(taskID: taskID, byMemberID: resolvedMemberID, in: context, now: now, calendar: calendar)
        }
    }

    /// Automatically clears any claims whose week/cycle expiration has passed so they return to the open pool,
    /// and clears expired 8-second inline widget undo grace windows.
    @discardableResult
    public static func reconcileExpiredClaims(
        in context: ModelContext,
        now: Date = .now
    ) throws -> Int {
        let tasks = try context.fetch(FetchDescriptor<ChoreTask>())
        var clearedCount = 0
        for task in tasks {
            var modifiedTask = false
            if task.claimedByMemberID != nil,
               let expiresAt = task.claimedExpiresAt,
               expiresAt <= now {
                task.claimedByMemberID = nil
                task.claimedExpiresAt = nil
                task.updatedAt = now
                modifiedTask = true
            }
            if task.pendingUndoCompletionID != nil,
               let undoExp = task.pendingUndoExpiresAt,
               undoExp <= now {
                task.pendingUndoCompletionID = nil
                task.pendingUndoExpiresAt = nil
                modifiedTask = true
            }
            if modifiedTask {
                clearedCount += 1
            }
        }
        if clearedCount > 0 {
            try context.save()
        }
        return clearedCount
    }

    public static func pauseReminders(
        scope: PauseScope,
        durationMinutes: Int,
        in context: ModelContext,
        now: Date = .now
    ) throws {
        let resumeAt = now.addingTimeInterval(Double(max(5, durationMinutes)) * 60.0)
        switch scope {
        case .singleTask(let taskID):
            let desc = FetchDescriptor<ChoreTask>(predicate: #Predicate { $0.id == taskID })
            if let task = try context.fetch(desc).first {
                task.pausedUntil = resumeAt
                task.updatedAt = now
            }
        case .entireHousehold:
            let households = try context.fetch(FetchDescriptor<Household>())
            for household in households {
                household.awayPauseUntil = resumeAt
                household.updatedAt = now
            }
        }
        try context.save()
        awaitableReconcileAndReloadWidgets(in: context, now: now)
    }

    public static func clearAwayPause(in context: ModelContext, now: Date = .now) throws {
        try endActiveVacationBreakEarly(in: context, now: now)
        let households = try context.fetch(FetchDescriptor<Household>())
        for household in households {
            household.awayPauseUntil = nil
            household.updatedAt = now
        }
        try context.save()
        awaitableReconcileAndReloadWidgets(in: context, now: now)
    }

    // MARK: - Vacation / Break Mode Management (Date & Time Range)

    /// Schedules or updates a Vacation / Break mode window (`startDate` -> `endDate`), syncing with `Household`
    /// and immediately purging/rescheduling notifications across the designated Date & Time range.
    @discardableResult
    public static func scheduleVacationBreak(
        _ window: VacationBreakWindow,
        in context: ModelContext,
        now: Date = .now
    ) throws -> VacationBreakWindow {
        let prefs = ADHOUSEDPreferences.shared
        var list = prefs.vacationBreaks.filter { $0.id != window.id && $0.endDate > now.addingTimeInterval(-60) }
        list.append(window)
        list.sort { $0.startDate < $1.startDate }
        prefs.vacationBreaks = list

        let households = try context.fetch(FetchDescriptor<Household>())
        let activeEnd = prefs.activeVacationBreak(at: now)?.endDate
        for household in households {
            household.awayPauseUntil = activeEnd
            household.updatedAt = now
        }
        try context.save()
        awaitableReconcileAndReloadWidgets(in: context, now: now)
        return window
    }

    public static func removeVacationBreak(
        id: UUID,
        in context: ModelContext,
        now: Date = .now
    ) throws {
        let prefs = ADHOUSEDPreferences.shared
        if let target = prefs.vacationBreaks.first(where: { $0.id == id }),
           target.isActive(at: now),
           target.freezeChoreDecay {
            try applyBreakDecayShift(for: target, effectiveEnd: now, in: context)
        }
        prefs.vacationBreaks.removeAll { $0.id == id }

        let households = try context.fetch(FetchDescriptor<Household>())
        let activeEnd = prefs.activeVacationBreak(at: now)?.endDate
        for household in households {
            household.awayPauseUntil = activeEnd
            household.updatedAt = now
        }
        try context.save()
        awaitableReconcileAndReloadWidgets(in: context, now: now)
    }

    public static func endActiveVacationBreakEarly(
        in context: ModelContext,
        now: Date = .now
    ) throws {
        let prefs = ADHOUSEDPreferences.shared
        let activeBreaks = prefs.vacationBreaks.filter { $0.isActive(at: now) }
        for brk in activeBreaks where brk.freezeChoreDecay {
            try applyBreakDecayShift(for: brk, effectiveEnd: now, in: context)
        }
        prefs.vacationBreaks.removeAll { $0.isActive(at: now) }

        let households = try context.fetch(FetchDescriptor<Household>())
        for household in households {
            household.awayPauseUntil = nil
            household.updatedAt = now
        }
        try context.save()
        awaitableReconcileAndReloadWidgets(in: context, now: now)
    }

    /// Reconciles any Vacation / Break windows whose `endDate` has now passed, shifting rolling chore intervals
    /// forward by the break duration so tasks don't pile up while away.
    public static func reconcileElapsedVacationBreaks(
        in context: ModelContext,
        now: Date = .now
    ) throws {
        let prefs = ADHOUSEDPreferences.shared
        var updatedList: [VacationBreakWindow] = []
        var didModifyTasks = false

        for brk in prefs.vacationBreaks {
            if brk.endDate <= now {
                if brk.freezeChoreDecay && brk.appliedDecayShiftSeconds <= 0 {
                    try applyBreakDecayShift(for: brk, effectiveEnd: brk.endDate, in: context)
                    didModifyTasks = true
                }
                // Drop expired breaks once reconciled
            } else {
                updatedList.append(brk)
            }
        }

        if updatedList != prefs.vacationBreaks {
            prefs.vacationBreaks = updatedList
        }
        if didModifyTasks {
            try context.save()
        }
    }

    private static func applyBreakDecayShift(
        for breakWindow: VacationBreakWindow,
        effectiveEnd: Date,
        in context: ModelContext
    ) throws {
        let shiftSeconds = max(0, effectiveEnd.timeIntervalSince(breakWindow.startDate) - breakWindow.appliedDecayShiftSeconds)
        guard shiftSeconds >= 60 else { return }

        let tasks = try context.fetch(FetchDescriptor<ChoreTask>())
        for task in tasks where !task.isArchived && task.scheduleMode == .rollingFromLastDone {
            if let anchor = task.effectiveFreshnessAnchor, anchor <= breakWindow.startDate {
                task.freshnessAnchorDate = min(effectiveEnd, anchor.addingTimeInterval(shiftSeconds))
                task.updatedAt = effectiveEnd
            } else if task.effectiveFreshnessAnchor == nil && task.createdAt <= breakWindow.startDate {
                let targetDays = max(1.0, task.intervalUnit.approximateDays(count: task.intervalCount))
                let defaultAnchor = breakWindow.startDate.addingTimeInterval(-targetDays * 86_400.0)
                task.freshnessAnchorDate = min(effectiveEnd, defaultAnchor.addingTimeInterval(shiftSeconds))
                task.updatedAt = effectiveEnd
            }
        }
    }

    public static func pauseSingleTaskUntil(
        taskID: UUID,
        resumeDate: Date?,
        in context: ModelContext,
        now: Date = .now
    ) throws {
        let desc = FetchDescriptor<ChoreTask>(predicate: #Predicate { $0.id == taskID })
        guard let task = try context.fetch(desc).first else { return }
        task.pausedUntil = resumeDate
        if let resumeDate, resumeDate > now {
            task.deferredUntilDate = resumeDate
        } else {
            task.deferredUntilDate = nil
        }
        task.updatedAt = now
        try context.save()
        awaitableReconcileAndReloadWidgets(in: context, now: now)
    }

    /// Guardrailed app-only deferral to tomorrow's Awake Start — tracks deferralCount so chronic avoidance stays gently visible.
    public static func deferTaskToTomorrow(
        taskID: UUID,
        reasonTag: String,
        byMemberID memberID: UUID?,
        in context: ModelContext,
        now: Date = .now,
        calendar: Calendar = .current
    ) throws {
        let desc = FetchDescriptor<ChoreTask>(predicate: #Predicate { $0.id == taskID })
        guard let task = try context.fetch(desc).first else { return }

        let household = try context.fetch(FetchDescriptor<Household>()).first
        let awakeStartMins = household?.awakeStartMinutes ?? (8 * 60 + 30)

        let startOfToday = calendar.startOfDay(for: now)
        let tomorrowStart = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? now.addingTimeInterval(86_400)
        let tomorrowAwake = tomorrowStart.addingTimeInterval(Double(awakeStartMins * 60))

        task.deferredUntilDate = tomorrowAwake
        task.deferralCount += 1
        task.pausedUntil = tomorrowAwake
        task.updatedAt = now

        let event = DeferralEvent(
            taskID: task.id,
            householdID: task.householdID,
            deferredAt: now,
            deferredByMemberID: memberID ?? ADHOUSEDPreferences.shared.activeMemberID,
            reasonTag: reasonTag
        )
        context.insert(event)
        try context.save()
        awaitableReconcileAndReloadWidgets(in: context, now: now)
    }

    // MARK: - Flexible Snooze Presets, Skip & No-Shame Fresh Start

    public enum SnoozePreset: String, CaseIterable, Identifiable, Sendable {
        case inTwoHours
        case thisEvening
        case tomorrowMorning
        case thisWeekend
        case nextWeek

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .inTwoHours: return "In 2 hours"
            case .thisEvening: return "This evening"
            case .tomorrowMorning: return "Tomorrow morning"
            case .thisWeekend: return "This weekend"
            case .nextWeek: return "Next week"
            }
        }

        public var iconSymbol: String {
            switch self {
            case .inTwoHours: return "clock.fill"
            case .thisEvening: return "moon.haze.fill"
            case .tomorrowMorning: return "sunrise.fill"
            case .thisWeekend: return "sofa.fill"
            case .nextWeek: return "calendar"
            }
        }
    }

    public static func resolveSnoozeDate(
        _ preset: SnoozePreset,
        household: Household?,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Date {
        let awakeStart = household?.awakeStartMinutes ?? (8 * 60 + 30)
        let awakeEnd = max(awakeStart + 60, household?.awakeEndMinutes ?? (21 * 60 + 30))
        let startOfToday = calendar.startOfDay(for: now)

        switch preset {
        case .inTwoHours:
            return NagSlotPlanner.clampToAwakeWindow(
                date: now.addingTimeInterval(2 * 3600),
                awakeStartMinutes: awakeStart,
                awakeEndMinutes: awakeEnd,
                calendar: calendar
            )

        case .thisEvening:
            let todayEvening = startOfToday.addingTimeInterval(18 * 3600)
            if now < todayEvening.addingTimeInterval(-1800) {
                return NagSlotPlanner.clampToAwakeWindow(
                    date: todayEvening,
                    awakeStartMinutes: awakeStart,
                    awakeEndMinutes: awakeEnd,
                    calendar: calendar
                )
            }
            let tomorrowStart = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? now.addingTimeInterval(86_400)
            return tomorrowStart.addingTimeInterval(Double(awakeStart * 60))

        case .tomorrowMorning:
            let tomorrowStart = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? now.addingTimeInterval(86_400)
            return tomorrowStart.addingTimeInterval(Double(awakeStart * 60))

        case .thisWeekend:
            let weekday = calendar.component(.weekday, from: now) // 1 = Sun ... 7 = Sat
            let saturdayAwakeToday = startOfToday.addingTimeInterval(Double(awakeStart * 60))
            if weekday == 7 && now < saturdayAwakeToday {
                return saturdayAwakeToday
            }
            let daysUntilSat = weekday == 7 ? 7 : ((7 - weekday + 7) % 7)
            let targetDay = calendar.date(byAdding: .day, value: max(1, daysUntilSat), to: startOfToday) ?? now.addingTimeInterval(86_400)
            return targetDay.addingTimeInterval(Double(awakeStart * 60))

        case .nextWeek:
            let weekday = calendar.component(.weekday, from: now) // 2 = Mon
            let daysUntilMon = weekday == 2 ? 7 : ((2 - weekday + 7) % 7)
            let targetDay = calendar.date(byAdding: .day, value: max(1, daysUntilMon), to: startOfToday) ?? now.addingTimeInterval(86_400)
            return targetDay.addingTimeInterval(Double(awakeStart * 60))
        }
    }

    public static func snoozeTask(
        taskID: UUID,
        preset: SnoozePreset,
        reasonTag: String = "Snoozed",
        byMemberID memberID: UUID? = nil,
        in context: ModelContext,
        now: Date = .now,
        calendar: Calendar = .current
    ) throws {
        let desc = FetchDescriptor<ChoreTask>(predicate: #Predicate { $0.id == taskID })
        guard let task = try context.fetch(desc).first else { return }

        let household = try context.fetch(FetchDescriptor<Household>()).first
        let targetDate = resolveSnoozeDate(preset, household: household, now: now, calendar: calendar)

        task.deferredUntilDate = targetDate
        task.pausedUntil = targetDate
        task.deferralCount += 1
        task.updatedAt = now

        let event = DeferralEvent(
            taskID: task.id,
            householdID: task.householdID,
            deferredAt: now,
            deferredByMemberID: memberID ?? ADHOUSEDPreferences.shared.activeMemberID,
            reasonTag: reasonTag
        )
        context.insert(event)
        try context.save()
        awaitableReconcileAndReloadWidgets(in: context, now: now)
    }

    /// The parts of a chore that postponing, pausing, skipping or claiming changes, kept so the change can be taken back.
    public struct ScheduleSnapshot: Sendable {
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

    /// Takes back a postponement, pause, skip or claim, including the history entry it left.
    public static func restoreSchedule(
        _ snapshot: ScheduleSnapshot,
        in context: ModelContext,
        now: Date = .now
    ) throws {
        let choreID = snapshot.choreID
        let takenAt = snapshot.takenAt
        let match = FetchDescriptor<ChoreTask>(predicate: #Predicate { $0.id == choreID })
        guard let chore = try context.fetch(match).first else { return }
        chore.deferredUntilDate = snapshot.deferredUntilDate
        chore.pausedUntil = snapshot.pausedUntil
        chore.freshnessAnchorDate = snapshot.freshnessAnchorDate
        chore.deferralCount = snapshot.deferralCount
        chore.claimedByMemberID = snapshot.claimedByMemberID
        chore.claimedExpiresAt = snapshot.claimedExpiresAt
        chore.updatedAt = now
        let events = FetchDescriptor<DeferralEvent>(
            predicate: #Predicate { $0.taskID == choreID && $0.deferredAt >= takenAt }
        )
        for event in try context.fetch(events) { context.delete(event) }
        try context.save()
        awaitableReconcileAndReloadWidgets(in: context, now: now)
    }

    /// Hides a chore everywhere without losing its history, or brings it back.
    public static func setArchived(
        _ isArchived: Bool,
        taskID: UUID,
        in context: ModelContext,
        now: Date = .now
    ) throws {
        let match = FetchDescriptor<ChoreTask>(predicate: #Predicate { $0.id == taskID })
        guard let chore = try context.fetch(match).first else { return }
        chore.isArchived = isArchived
        chore.updatedAt = now
        try context.save()
        FocusTimerController.shared.reconcile(in: context)
        awaitableReconcileAndReloadWidgets(in: context, now: now)
    }

    /// Marks the current cycle satisfied without logging a real completion (doesn't touch `lastCompletedAt` or `totalCompletionsCount`).
    public static func skipCurrentOccurrence(
        taskID: UUID,
        in context: ModelContext,
        now: Date = .now
    ) throws {
        let desc = FetchDescriptor<ChoreTask>(predicate: #Predicate { $0.id == taskID })
        guard let task = try context.fetch(desc).first else { return }

        task.freshnessAnchorDate = now
        task.deferredUntilDate = nil
        task.pausedUntil = nil
        task.deferralCount = 0
        task.updatedAt = now

        try context.save()
        awaitableReconcileAndReloadWidgets(in: context, now: now)
    }

    public struct FreshStartSnapshotItem: Codable, Equatable, Sendable {
        public let taskID: UUID
        public let previousFreshnessAnchorDate: Date?
        public let previousDeferredUntilDate: Date?
        public let previousPausedUntil: Date?
        public let previousDeferralCount: Int
    }

    public struct FreshStartResult: Codable, Equatable, Sendable {
        public let items: [FreshStartSnapshotItem]
        public let spreadTaskCount: Int
    }

    /// Re-spreads an overwhelming backlog of due/overdue chores over the coming days (capped at `maxPerDay`),
    /// keeping `.cutoffSystemAlarm` tasks (e.g. pet meds, trash night) actionable today when `keepAlarmTierToday` is true.
    @discardableResult
    public static func performFreshStart(
        maxPerDay: Int = 2,
        keepAlarmTierToday: Bool = true,
        in context: ModelContext,
        now: Date = .now,
        calendar: Calendar = .current
    ) throws -> FreshStartResult {
        let safeMaxPerDay = max(1, maxPerDay)
        let household = try context.fetch(FetchDescriptor<Household>()).first
        let awakeStart = household?.awakeStartMinutes ?? (8 * 60 + 30)
        let startOfToday = calendar.startOfDay(for: now)

        let allTasks = try context.fetch(FetchDescriptor<ChoreTask>())
        let activeTasks = allTasks.filter { !$0.isArchived }
        let sortedDue = FreshnessCalculator.sortedByUrgency(
            tasks: activeTasks,
            forMemberID: ADHOUSEDPreferences.shared.activeMemberID,
            now: now,
            calendar: calendar
        )
        .filter { $0.snapshot.isActionableToday && !$0.task.hasActiveUndoGraceWindow(at: now) }

        var keptTodayCount = 0
        var tasksToSpread: [ChoreTask] = []

        for pair in sortedDue {
            let task = pair.task
            if keepAlarmTierToday && task.intensityTier == .cutoffSystemAlarm {
                keptTodayCount += 1
                continue
            }
            if keptTodayCount < safeMaxPerDay {
                keptTodayCount += 1
                continue
            }
            tasksToSpread.append(task)
        }

        var snapshotItems: [FreshStartSnapshotItem] = []
        for (idx, task) in tasksToSpread.enumerated() {
            snapshotItems.append(
                FreshStartSnapshotItem(
                    taskID: task.id,
                    previousFreshnessAnchorDate: task.freshnessAnchorDate,
                    previousDeferredUntilDate: task.deferredUntilDate,
                    previousPausedUntil: task.pausedUntil,
                    previousDeferralCount: task.deferralCount
                )
            )

            let dayOffset = (idx / safeMaxPerDay) + 1
            let targetDayStart = calendar.date(byAdding: .day, value: dayOffset, to: startOfToday) ?? now.addingTimeInterval(Double(dayOffset) * 86_400)
            let targetAwakeDate = targetDayStart.addingTimeInterval(Double(awakeStart * 60))

            if task.scheduleMode == .rollingFromLastDone {
                let targetSeconds = max(1.0, task.intervalUnit.approximateDays(count: task.intervalCount)) * 86_400.0
                task.freshnessAnchorDate = targetAwakeDate.addingTimeInterval(-targetSeconds)
                // Set `deferredUntilDate` so long-interval tasks don't trip the 5% due-today threshold early, without counting as a deferral.
                task.deferredUntilDate = targetAwakeDate
                task.pausedUntil = nil
            } else {
                task.deferredUntilDate = targetAwakeDate
                task.pausedUntil = targetAwakeDate
            }
            task.deferralCount = 0
            task.updatedAt = now
        }

        if !snapshotItems.isEmpty {
            try context.save()
            awaitableReconcileAndReloadWidgets(in: context, now: now)
        }

        return FreshStartResult(items: snapshotItems, spreadTaskCount: snapshotItems.count)
    }

    public static func revertFreshStart(
        _ result: FreshStartResult,
        in context: ModelContext,
        now: Date = .now
    ) throws {
        let allTasks = try context.fetch(FetchDescriptor<ChoreTask>())
        let tasksByID = Dictionary(uniqueKeysWithValues: allTasks.map { ($0.id, $0) })

        for item in result.items {
            guard let task = tasksByID[item.taskID] else { continue }
            task.freshnessAnchorDate = item.previousFreshnessAnchorDate
            task.deferredUntilDate = item.previousDeferredUntilDate
            task.pausedUntil = item.previousPausedUntil
            task.deferralCount = item.previousDeferralCount
            task.updatedAt = now
        }

        try context.save()
        awaitableReconcileAndReloadWidgets(in: context, now: now)
    }

    /// Bootstraps a new household, members, and staggered starter chores from Onboarding.
    @discardableResult
    public static func bootstrapHousehold(
        householdName: String,
        memberSpecs: [(name: String, emoji: String, hex: String)],
        selectedTemplates: [(template: StarterChoreTemplate, seed: InitialFreshnessSeed, assignment: AssignmentMode)],
        in context: ModelContext,
        now: Date = .now
    ) throws -> Household {
        let existingHouseholds = try context.fetch(FetchDescriptor<Household>())
        let household: Household
        if let first = existingHouseholds.first {
            first.name = householdName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Our Home" : householdName
            first.updatedAt = now
            household = first
        } else {
            household = Household(
                name: householdName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Our Home" : householdName,
                createdAt: now,
                updatedAt: now
            )
            context.insert(household)
        }

        let existingMembers = try context.fetch(FetchDescriptor<HouseholdMember>())
        var createdMembers: [HouseholdMember] = existingMembers
        if existingMembers.isEmpty {
            let safeSpecs = memberSpecs.isEmpty
                ? [("Me", "🦊", "#4E9F6E")]
                : memberSpecs
            createdMembers = safeSpecs.enumerated().map { idx, spec in
                let member = HouseholdMember(
                    householdID: household.id,
                    displayName: spec.name,
                    emoji: spec.emoji,
                    accentHex: spec.hex,
                    sortOrder: idx,
                    createdAt: now
                )
                context.insert(member)
                return member
            }
        }

        if ADHOUSEDPreferences.shared.activeMemberID == nil {
            ADHOUSEDPreferences.shared.activeMemberID = createdMembers.first?.id
        }

        let memberIDs = createdMembers.map(\.id)
        let total = selectedTemplates.count

        for (idx, item) in selectedTemplates.enumerated() {
            let seededLastDone = StarterCatalogSeeder.initialLastCompletedDate(
                for: item.template,
                seed: item.seed,
                indexInBatch: idx,
                totalBatchCount: total,
                now: now
            )

            let effectiveMode: AssignmentMode = memberIDs.count > 1 ? item.assignment : .anyone
            let assignedIDs: [UUID]
            switch effectiveMode {
            case .anyone:
                assignedIDs = []
            case .assigned:
                assignedIDs = [memberIDs[idx % memberIDs.count]]
            case .alternating:
                assignedIDs = memberIDs
            }

            let chore = ChoreTask(
                householdID: household.id,
                title: item.template.title,
                iconSymbol: item.template.iconSymbol,
                room: item.template.room,
                scheduleMode: item.template.scheduleMode,
                intervalUnit: item.template.intervalUnit,
                intervalCount: item.template.intervalCount,
                fixedRuleKind: .weeklyDays,
                fixedWeekdays: item.template.fixedWeekdays,
                lastCompletedAt: seededLastDone,
                lastCompletedByMemberID: seededLastDone != nil && !memberIDs.isEmpty ? memberIDs[(idx + 1) % memberIDs.count] : nil,
                energyLevel: item.template.energyLevel,
                estimatedMinutes: item.template.estimatedMinutes,
                remindersEnabled: true,
                nagIntervalMinutes: item.template.suggestedNagMinutes,
                intensityTier: item.template.suggestedTier,
                assignmentMode: effectiveMode,
                assignedMemberIDs: assignedIDs,
                currentTurnIndex: idx % max(1, memberIDs.count),
                firstStep: item.template.firstStep,
                createdAt: now
            )
            context.insert(chore)
        }

        ADHOUSEDPreferences.shared.hasCompletedOnboarding = true
        try context.save()
        awaitableReconcileAndReloadWidgets(in: context, now: now)
        return household
    }

    /// Adds one or more catalog templates to an existing household without overwriting the household's name or members.
    @discardableResult
    public static func adoptCatalogTemplates(
        _ selectedTemplates: [(template: StarterChoreTemplate, seed: InitialFreshnessSeed, assignment: AssignmentMode)],
        in context: ModelContext,
        now: Date = .now
    ) throws -> [ChoreTask] {
        guard !selectedTemplates.isEmpty else { return [] }
        let existingHouseholds = try context.fetch(FetchDescriptor<Household>())
        let household: Household
        if let first = existingHouseholds.first {
            household = first
        } else {
            let created = Household(name: "Our Home", createdAt: now, updatedAt: now)
            context.insert(created)
            household = created
        }

        let members = try context.fetch(FetchDescriptor<HouseholdMember>(sortBy: [SortDescriptor(\.sortOrder)]))
        let memberIDs = members.map(\.id)
        let total = selectedTemplates.count
        var inserted: [ChoreTask] = []

        for (idx, item) in selectedTemplates.enumerated() {
            let seededLastDone = StarterCatalogSeeder.initialLastCompletedDate(
                for: item.template,
                seed: item.seed,
                indexInBatch: idx,
                totalBatchCount: total,
                now: now
            )

            let effectiveMode: AssignmentMode = memberIDs.count > 1 ? item.assignment : .anyone
            let assignedIDs: [UUID]
            switch effectiveMode {
            case .anyone:
                assignedIDs = []
            case .assigned:
                assignedIDs = memberIDs.isEmpty ? [] : [memberIDs[idx % memberIDs.count]]
            case .alternating:
                assignedIDs = memberIDs
            }

            let chore = ChoreTask(
                householdID: household.id,
                title: item.template.title,
                iconSymbol: item.template.iconSymbol,
                room: item.template.room,
                scheduleMode: item.template.scheduleMode,
                intervalUnit: item.template.intervalUnit,
                intervalCount: item.template.intervalCount,
                fixedRuleKind: .weeklyDays,
                fixedWeekdays: item.template.fixedWeekdays,
                lastCompletedAt: seededLastDone,
                lastCompletedByMemberID: seededLastDone != nil && !memberIDs.isEmpty ? memberIDs[(idx + 1) % memberIDs.count] : nil,
                energyLevel: item.template.energyLevel,
                estimatedMinutes: item.template.estimatedMinutes,
                remindersEnabled: true,
                nagIntervalMinutes: item.template.suggestedNagMinutes,
                intensityTier: item.template.suggestedTier,
                assignmentMode: effectiveMode,
                assignedMemberIDs: assignedIDs,
                currentTurnIndex: idx % max(1, memberIDs.count),
                firstStep: item.template.firstStep,
                createdAt: now
            )
            context.insert(chore)
            inserted.append(chore)
        }

        try context.save()
        awaitableReconcileAndReloadWidgets(in: context, now: now)
        return inserted
    }

    // MARK: - After a change

    /// Reminders, Live Activities and sync catching up with the latest change. App Intents wait for it, because the
    /// system may suspend the app as soon as an intent returns.
    public private(set) static var followUp: Task<Void, Never>?
    private static var changeCount = 0

    public static func awaitableReconcileAndReloadWidgets(in context: ModelContext, now: Date = .now) {
        #if canImport(WidgetKit)
        let bundlePath = Bundle.main.bundlePath
        if bundlePath.hasSuffix(".app") || bundlePath.hasSuffix(".appex") {
            WidgetCenter.shared.reloadAllTimelines()
        }
        #endif
        guard SharedAppGroup.isMainAppProcess else { return }
        changeCount += 1
        let change = changeCount
        let previous = followUp
        followUp = Task { @MainActor in
            await previous?.value
            // When several changes come at once, the last one does the work for all of them.
            guard change == changeCount else { return }
            await ReminderCoordinator.shared.reconcileAll(in: context, now: now)
            HouseholdCloudSyncService.shared.pushChangesIfConnected(in: context)
        }
    }
}
