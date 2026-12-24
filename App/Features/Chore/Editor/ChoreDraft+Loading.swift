import ADHOUSEDCore
import Foundation

extension ChoreDraft {
    /// A chore as it is now, ready to be edited.
    init(chore: ChoreTask, home: HouseholdSnapshot, calendar: Calendar = .current) {
        self.init(home: home, calendar: calendar)
        title = chore.title
        iconSymbol = chore.iconSymbol
        room = chore.room
        schedule.mode = chore.scheduleMode
        schedule.interval = ChoreInterval(count: chore.intervalCount, unit: chore.intervalUnit).simplified
        if chore.scheduleMode == .fixedCalendar {
            useSetDays(chore.fixedRuleKind, weekdays: chore.fixedWeekdays, dayOfMonth: chore.fixedDayOfMonth)
        }
        setMinutes(chore.estimatedMinutes)
        effort = chore.energyLevel
        reminders = Reminders(
            isOn: chore.remindersEnabled,
            style: chore.intensityTier,
            intervalMinutes: chore.nagIntervalMinutes,
            alarmMinutes: chore.alarmCutoffMinutes
        )
        useOwner(chore.assignmentMode, memberIDs: chore.assignedMemberIDs, turn: chore.currentTurnIndex)
        // Older chores repeat the first step in the list, so this takes them the way the timer shows them.
        let hasFirstStep = !chore.firstStep.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        firstStep = hasFirstStep ? chore.timerSteps[0] : ""
        steps = chore.timerSteps.dropFirst(hasFirstStep ? 1 : 0).map { Step(text: $0) }
        start = Start(lastDone: chore.lastCompletedAt, lastDoneBy: chore.lastCompletedByMemberID)
        if chore.lastCompletedAt == nil, !chore.isTaskPaused(at: home.now),
           let firstDue = chore.deferredUntilDate, firstDue > home.now {
            start.firstDue = firstDue
        }
    }

    /// What was understood from a typed line, or the room or catalog chore someone started from.
    init(_ typed: QuickAddDraft, home: HouseholdSnapshot, calendar: Calendar = .current) {
        self.init(home: home, calendar: calendar)
        title = typed.title
        iconSymbol = typed.iconSymbol
        room = typed.room
        schedule.mode = typed.scheduleMode
        schedule.interval = ChoreInterval(count: typed.intervalCount, unit: typed.intervalUnit).simplified
        if typed.scheduleMode == .fixedCalendar {
            useSetDays(typed.fixedRuleKind, weekdays: typed.fixedWeekdays, dayOfMonth: typed.fixedDayOfMonth)
        }
        setMinutes(typed.estimatedMinutes)
        effort = typed.energyLevel
        reminders = Reminders(
            isOn: typed.remindersEnabled,
            style: typed.reminderStyle,
            intervalMinutes: typed.reminderIntervalMinutes,
            alarmMinutes: typed.alarmMinutes
        )
        firstStep = typed.firstStep
        if typed.wantsTakeTurns, owner.turnOrder.count > 1 {
            owner.mode = .alternating
        } else if let person = home.members.first(where: { $0.displayName == typed.memberName }) {
            owner.mode = .assigned
            owner.personID = person.id
        }
        if typed.firstDue == .justDone {
            start = Start(lastDone: home.now, lastDoneBy: home.activeMember?.id)
        } else {
            start.firstDue = typed.firstDue.date(from: home.now, calendar: calendar)
        }
    }

    /// Nothing chosen yet. The person using this iPhone comes first wherever someone has to be picked.
    private init(home: HouseholdSnapshot, calendar: Calendar) {
        let people = home.members.map(\.id)
        let me = home.activeMember.flatMap { people.firstIndex(of: $0.id) } ?? 0
        self.init(
            schedule: Schedule(startingFrom: home.now, calendar: calendar),
            owner: Owner(personID: home.activeMember?.id, turnOrder: people.rotated(toStartAt: me))
        )
    }

    private mutating func useSetDays(_ rule: FixedCalendarRuleKind, weekdays: [Int], dayOfMonth: Int) {
        schedule.rule = rule
        switch rule {
        case .weeklyDays: if !weekdays.isEmpty { schedule.weekdays = Set(weekdays) }
        case .monthlyDay: schedule.dayOfMonth = min(max(1, dayOfMonth), 28)
        }
    }

    /// People who have left the home are dropped. When nobody is left, the chore is up to anyone.
    private mutating func useOwner(_ mode: AssignmentMode, memberIDs: [UUID], turn: Int) {
        let livingHere = Set(owner.turnOrder)
        let order = memberIDs.rotated(toStartAt: mode == .alternating ? turn : 0).filter(livingHere.contains)
        guard mode != .anyone, let next = order.first else { return }
        owner.personID = next
        if mode == .alternating, order.count > 1 {
            owner.mode = .alternating
            owner.turnOrder = order
        } else {
            owner.mode = .assigned
        }
    }
}

private extension QuickAddDraft.FirstDue {
    /// The start of the day it falls on, or `nil` for right away.
    func date(from now: Date, calendar: Calendar) -> Date? {
        switch self {
        case .today, .justDone:
            nil
        case .tomorrow:
            calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))
        case .thisWeekend:
            calendar.isDateInWeekend(now) ? nil : calendar.nextWeekend(startingAfter: now)?.start
        case .weekday(let day):
            calendar.nextDate(after: now, matching: DateComponents(weekday: day), matchingPolicy: .nextTime)
        }
    }
}
