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
            sprintSecondsElapsed: sprintSecondsElapsed
        )
        context.insert(record)

        task.lastCompletedAt = now
        task.lastCompletedByMemberID = effectiveActorID
        task.deferredUntilDate = nil
        task.pausedUntil = nil
        task.claimedByMemberID = nil
        task.claimedExpiresAt = nil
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

        task.lastCompletedAt = record.previousLastCompletedAt
        task.lastCompletedByMemberID = record.previousLastCompletedByMemberID
        task.currentTurnIndex = record.previousTurnIndex
        task.deferredUntilDate = record.previousDeferredUntilDate
        task.claimedByMemberID = record.previousClaimedByMemberID
        task.claimedExpiresAt = record.previousClaimedExpiresAt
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
            if let lastDone = task.lastCompletedAt, lastDone <= breakWindow.startDate {
                task.lastCompletedAt = min(effectiveEnd, lastDone.addingTimeInterval(shiftSeconds))
                task.updatedAt = effectiveEnd
            } else if task.lastCompletedAt == nil && task.createdAt <= breakWindow.startDate {
                task.createdAt = min(effectiveEnd, task.createdAt.addingTimeInterval(shiftSeconds))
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
                createdAt: now
            )
            context.insert(chore)
            inserted.append(chore)
        }

        try context.save()
        awaitableReconcileAndReloadWidgets(in: context, now: now)
        return inserted
    }

    public static func awaitableReconcileAndReloadWidgets(in context: ModelContext, now: Date = .now) {
        let bundlePath = Bundle.main.bundlePath
        let isBundledAppOrExtension = bundlePath.hasSuffix(".app") || bundlePath.hasSuffix(".appex")
        #if canImport(WidgetKit)
        if isBundledAppOrExtension {
            WidgetCenter.shared.reloadAllTimelines()
        }
        #endif
        guard SharedAppGroup.isMainAppProcess else { return }
        HouseholdCloudSyncService.shared.pushChangesIfConnected(in: context)
        let container = SharedAppGroup.sharedModelContainer
        Task { @MainActor in
            await ReminderCoordinator.shared.reconcileAll(in: context, now: now)
            withExtendedLifetime(container) {}
        }
    }
}
