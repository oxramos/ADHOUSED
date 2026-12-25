import ADHOUSEDCore
import Foundation
import SwiftData

extension ChoreDraft {
    /// Saves the draft as a new chore, or onto the chore it was made from, and lets reminders and widgets catch up.
    /// - Parameter original: What the draft looked like when editing began, or `nil` for a new chore.
    @MainActor
    @discardableResult
    func save(
        onto chore: ChoreTask?,
        changedFrom original: ChoreDraft?,
        in context: ModelContext,
        now: Date = .now
    ) throws -> ChoreTask {
        let draft = tidied
        let saved: ChoreTask
        do {
            if let chore {
                saved = chore
            } else {
                let householdID = try Self.householdID(in: context, now: now)
                saved = ChoreTask(householdID: householdID, title: draft.title, createdAt: now)
                context.insert(saved)
            }
            draft.apply(to: saved, changedFrom: original, now: now)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        // A running timer shows the chore's name and icon.
        FocusTimerController.shared.reconcile(in: context)
        TaskActionService.awaitableReconcileAndReloadWidgets(in: context, now: now)
        return saved
    }

    /// Saves the draft as a new chore. Something done today is a real win, so that goes into the history as well.
    @MainActor
    func saveAsNewChore(in context: ModelContext, now: Date = .now, calendar: Calendar = .current) throws -> ChoreTask {
        guard let lastDone = start.lastDone, calendar.isDate(lastDone, inSameDayAs: now) else {
            return try save(onto: nil, changedFrom: nil, in: context, now: now)
        }
        var draft = self
        draft.start = Start()
        let chore = try draft.save(onto: nil, changedFrom: nil, in: context, now: now)
        try TaskActionService.completeTask(
            taskID: chore.id,
            byMemberID: start.lastDoneBy,
            enableWidgetUndoWindow: false,
            in: context,
            now: now
        )
        // That passed the turn on, but whoever wrote the chore already said who's next.
        if owner.mode == .alternating, owner.memberIDs.first != chore.lastCompletedByMemberID {
            chore.currentTurnIndex = 0
            try context.save()
        }
        return chore
    }

    /// Takes an edit back: `self` is the chore as it was before `edited` was saved onto it.
    @MainActor
    func undo(
        _ edited: ChoreDraft,
        scheduleBefore: TaskActionService.ScheduleSnapshot,
        in context: ModelContext,
        now: Date = .now
    ) throws {
        let choreID = scheduleBefore.choreID
        let match = FetchDescriptor<ChoreTask>(predicate: #Predicate { $0.id == choreID })
        guard let chore = try context.fetch(match).first else { return }
        do {
            apply(to: chore, changedFrom: edited.tidied, now: now)
            try TaskActionService.restoreSchedule(scheduleBefore, in: context, now: now)
        } catch {
            context.rollback()
            throw error
        }
        FocusTimerController.shared.reconcile(in: context)
    }

    @MainActor
    private static func householdID(in context: ModelContext, now: Date) throws -> UUID {
        if let household = try context.fetch(FetchDescriptor<Household>()).first { return household.id }
        let household = Household(name: "Our Home", createdAt: now, updatedAt: now)
        context.insert(household)
        return household.id
    }

    /// Puts the draft onto a chore. Whose it is and where its clock starts are only written when they were changed
    /// here: someone else in the home may have finished the chore while the editor was open.
    func apply(
        to chore: ChoreTask,
        changedFrom original: ChoreDraft?,
        now: Date = .now,
        calendar: Calendar = .current
    ) {
        chore.title = title
        chore.iconSymbol = iconSymbol
        chore.room = room
        chore.estimatedMinutes = minutes
        // Version 1.6 on another iPhone in the home still reads this one.
        chore.sprintDurationMinutes = min(15, max(2, minutes))
        chore.energyLevel = effort
        chore.remindersEnabled = reminders.isOn
        chore.intensityTier = reminders.style
        chore.nagIntervalMinutes = reminders.intervalMinutes
        chore.alarmCutoffMinutes = reminders.alarmMinutes
        chore.firstStep = firstStep
        chore.microSteps = steps.map(\.text)
        applySchedule(to: chore)
        applyOwner(to: chore, changedFrom: original?.owner)
        applyStart(to: chore, changedFrom: original, now: now, calendar: calendar)
        chore.noteEdit(at: now)
    }

    private func applySchedule(to chore: ChoreTask) {
        chore.scheduleMode = schedule.mode
        switch schedule.mode {
        case .rollingFromLastDone, .flexibleWhenAble:
            chore.intervalUnit = schedule.interval.unit
            chore.intervalCount = schedule.interval.count
        case .fixedCalendar:
            chore.fixedRuleKind = schedule.rule
            switch schedule.rule {
            case .weeklyDays: chore.fixedWeekdays = Array(schedule.weekdays)
            case .monthlyDay: chore.fixedDayOfMonth = schedule.dayOfMonth
            }
        }
    }

    private func applyOwner(to chore: ChoreTask, changedFrom original: Owner?) {
        let isChanged = owner.mode != original?.mode || owner.memberIDs != original?.memberIDs
        if isChanged {
            chore.assignmentMode = owner.memberIDs.isEmpty ? .anyone : owner.mode
            chore.assignedMemberIDs = owner.memberIDs
            chore.currentTurnIndex = 0
        }
        // "I'll take it" only makes sense for chores that wait for whoever has time.
        if isChanged || !chore.isFlexibleWhenAble {
            chore.claimedByMemberID = nil
            chore.claimedExpiresAt = nil
        }
    }

    private func applyStart(to chore: ChoreTask, changedFrom original: ChoreDraft?, now: Date, calendar: Calendar) {
        let hasNewSchedule = original.map { !schedule.matches($0.schedule) } ?? true
        // The first due date is kept as the end of an interval, so it has to follow a new interval too.
        if start != original?.start || (hasNewSchedule && start.firstDue != nil) {
            chore.lastCompletedAt = start.lastDone
            chore.lastCompletedByMemberID = start.lastDoneBy
            chore.freshnessAnchorDate = nil
            if !chore.isTaskPaused(at: now) { chore.deferredUntilDate = nil }
            if start.lastDone == nil, let firstDue = start.firstDue, firstDue > now { wait(for: firstDue, on: chore) }
        }
        // Set days that went by before they were chosen don't count: the chore waits for the next one.
        if schedule.mode == .fixedCalendar, hasNewSchedule, !schedule.includes(now, calendar: calendar) {
            chore.freshnessAnchorDate = max(now, chore.freshnessAnchorDate ?? now)
        }
    }

    private func wait(for firstDue: Date, on chore: ChoreTask) {
        chore.pausedUntil = nil
        chore.deferredUntilDate = firstDue
        switch schedule.mode {
        case .rollingFromLastDone:
            chore.freshnessAnchorDate = firstDue.addingTimeInterval(-schedule.interval.approximateDays * 86_400)
        case .fixedCalendar:
            chore.freshnessAnchorDate = firstDue.addingTimeInterval(-1)
        case .flexibleWhenAble:
            break
        }
    }
}
