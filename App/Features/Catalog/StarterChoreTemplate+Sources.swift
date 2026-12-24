import ADHOUSEDCore

extension StarterChoreTemplate {
    /// A template that makes another chore like this one.
    init(copying chore: ChoreTask) {
        self.init(
            title: chore.title,
            iconSymbol: chore.iconSymbol,
            room: chore.room,
            scheduleMode: chore.scheduleMode,
            intervalUnit: chore.intervalUnit,
            intervalCount: chore.intervalCount,
            fixedWeekdays: chore.fixedWeekdays,
            energyLevel: chore.energyLevel,
            estimatedMinutes: chore.estimatedMinutes,
            suggestedNagMinutes: chore.nagIntervalMinutes,
            suggestedTier: chore.intensityTier,
            isCustom: true,
            firstStep: chore.firstStep
        )
        replaceDayOfMonth(chore.fixedRuleKind)
    }

    /// A chore someone typed in, such as "Clean the gutters every 6 months".
    init(typed text: String) {
        let draft = QuickAddParser.parse(text)
        self.init(
            title: draft.title,
            iconSymbol: draft.iconSymbol,
            room: draft.room,
            scheduleMode: draft.scheduleMode,
            intervalUnit: draft.intervalUnit,
            intervalCount: draft.intervalCount,
            fixedWeekdays: draft.fixedWeekdays,
            energyLevel: draft.energyLevel,
            estimatedMinutes: draft.estimatedMinutes,
            suggestedNagMinutes: draft.reminderIntervalMinutes,
            suggestedTier: draft.reminderStyle,
            isCustom: true,
            firstStep: draft.firstStep
        )
        replaceDayOfMonth(draft.fixedRuleKind)
    }

    /// Templates know set days of the week but not of the month, so "on day 15" becomes "every month".
    private mutating func replaceDayOfMonth(_ rule: FixedCalendarRuleKind) {
        guard scheduleMode == .fixedCalendar, rule == .monthlyDay else { return }
        scheduleMode = .rollingFromLastDone
        intervalUnit = .months
        intervalCount = 1
    }
}
