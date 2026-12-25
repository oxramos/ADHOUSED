import ADHOUSEDCore

/// How often a chore comes around, as one value that a menu can offer.
enum RhythmChoice: Hashable {
    case every(ChoreInterval)
    case whenever(ChoreInterval)
    /// 1 (Sunday) to 7 (Saturday).
    case weekdays([Int])
    case dayOfMonth(Int)

    init(_ draft: QuickAddDraft) {
        let interval = ChoreInterval(count: draft.intervalCount, unit: draft.intervalUnit).simplified
        self = switch (draft.scheduleMode, draft.fixedRuleKind) {
        case (.rollingFromLastDone, _): .every(interval)
        case (.flexibleWhenAble, _): .whenever(interval)
        case (.fixedCalendar, .weeklyDays): .weekdays(draft.fixedWeekdays.sorted())
        case (.fixedCalendar, .monthlyDay): .dayOfMonth(draft.fixedDayOfMonth)
        }
    }

    func apply(to draft: inout QuickAddDraft) {
        switch self {
        case .every(let interval), .whenever(let interval):
            draft.scheduleMode = if case .every = self { .rollingFromLastDone } else { .flexibleWhenAble }
            draft.intervalCount = interval.count
            draft.intervalUnit = interval.unit
        case .weekdays(let days):
            draft.scheduleMode = .fixedCalendar
            draft.fixedRuleKind = .weeklyDays
            draft.fixedWeekdays = days
        case .dayOfMonth(let day):
            draft.scheduleMode = .fixedCalendar
            draft.fixedRuleKind = .monthlyDay
            draft.fixedDayOfMonth = day
        }
    }

    var title: String {
        var draft = QuickAddDraft()
        apply(to: &draft)
        return draft.scheduleSummary
    }

    /// Set days don't have one.
    var interval: ChoreInterval? {
        switch self {
        case .every(let interval), .whenever(let interval): interval
        case .weekdays, .dayOfMonth: nil
        }
    }
}

/// How a chore reminds people, as one value that a menu can offer.
enum ReminderChoice: Hashable {
    case off, gentle, sticky
    /// Rings at this time, in minutes after midnight.
    case alarm(Int)

    init(_ draft: QuickAddDraft) {
        self = switch draft.reminderStyle {
        case _ where !draft.remindersEnabled: .off
        case .gentlePings: .gentle
        case .stickyLiveActivity: .sticky
        case .cutoffSystemAlarm: .alarm(draft.alarmMinutes)
        }
    }

    func apply(to draft: inout QuickAddDraft) {
        draft.remindersEnabled = self != .off
        switch self {
        case .off: break
        case .gentle: draft.reminderStyle = .gentlePings
        case .sticky: draft.reminderStyle = .stickyLiveActivity
        case .alarm(let minutes):
            draft.reminderStyle = .cutoffSystemAlarm
            draft.alarmMinutes = minutes
        }
    }
}

/// Whose chore it is, as one value that a menu can offer.
enum OwnerChoice: Hashable {
    case anyone, takeTurns
    case person(String)

    init(_ draft: QuickAddDraft) {
        self = draft.wantsTakeTurns ? .takeTurns : draft.memberName.map(Self.person) ?? .anyone
    }

    func apply(to draft: inout QuickAddDraft) {
        draft.wantsTakeTurns = self == .takeTurns
        draft.memberName = if case .person(let name) = self { name } else { nil }
    }
}
