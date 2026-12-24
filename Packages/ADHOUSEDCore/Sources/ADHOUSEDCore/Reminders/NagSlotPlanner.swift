import Foundation

/// Decides which reminders go out and when. Pure logic: the same chores, settings and moment always give the same
/// answer, down to the second, so nothing has to be rescheduled when nothing changed.
public enum NagSlotPlanner {
    /// The reminders of the next day and a half for one person, soonest first.
    public static func computeSlots(
        tasks: [ChoreTask],
        household: Household?,
        activeMemberID: UUID?,
        vacationBreaks: [VacationBreakWindow]? = nil,
        openChoresDigestConfig: OpenChoresDigestConfig? = nil,
        quietTodayTaskIDs: Set<UUID>? = nil,
        maxSlots: Int = NagNotificationConstants.maxBudgetSlots,
        horizonHours: Int = 36,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [PlannedNagSlot] {
        let preferences = ADHOUSEDPreferences.shared
        let due = DueCalendar(
            household: household,
            breaks: vacationBreaks ?? preferences.activeOrUpcomingVacationBreaks(at: now),
            memberID: activeMemberID,
            now: now,
            calendar: calendar
        )
        var options = ReminderOptions()
        options.weeklySummary = openChoresDigestConfig ?? preferences.openChoresDigestConfig
        options.setAsideToday = quietTodayTaskIDs ?? TodaysChores(
            tasks,
            memberID: activeMemberID,
            capacity: preferences.activeDailyCapacity(at: now, calendar: calendar),
            now: now,
            calendar: calendar
        ).setAside
        options.maxSlots = maxSlots
        options.horizonHours = horizonHours
        return ReminderPlanner(chores: tasks, due: due, options: options).slots()
    }

    /// The end of a break for a date inside one, moved into the daytime hours. Other dates stay as they are.
    public static func advancePastVacationBreaks(
        date: Date,
        breaks: [VacationBreakWindow],
        awakeStartMinutes: Int,
        awakeEndMinutes: Int,
        calendar: Calendar
    ) -> Date {
        let hours = DaytimeHours(startMinutes: awakeStartMinutes, endMinutes: awakeEndMinutes, calendar: calendar)
        var current = date
        // One break can start before another is over.
        while let pause = breaks.first(where: { $0.contains(current) }) {
            current = hours.next(from: pause.endDate)
        }
        return current
    }

    /// A date in the daytime hours stays as it is. Any other moves to the next time a day starts.
    public static func clampToAwakeWindow(
        date: Date,
        awakeStartMinutes: Int,
        awakeEndMinutes: Int,
        calendar: Calendar
    ) -> Date {
        DaytimeHours(startMinutes: awakeStartMinutes, endMinutes: awakeEndMinutes, calendar: calendar).next(from: date)
    }

    public static func notificationCopy(
        for slot: PlannedNagSlot,
        calendar: Calendar = .current
    ) -> (title: String, body: String) {
        NotificationCopy.reminder(for: slot, calendar: calendar)
    }
}
