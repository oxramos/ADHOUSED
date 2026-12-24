@testable import ADHOUSEDCore
import Foundation
import SwiftUI
import Testing

/// A home whose daytime hours are 8:30 AM to 9:30 PM, in a city that changes its clocks.
private struct SampleHome {
    let household: Household
    let calendar: Calendar

    init(timeZone: String = "America/New_York") throws {
        household = Household(name: "Sample home", awakeStartMinutes: 8 * 60 + 30, awakeEndMinutes: 21 * 60 + 30)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: timeZone))
        self.calendar = calendar
    }

    /// A moment in November 2026 unless another month is given. November 11 is a Wednesday.
    func date(_ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 11) throws -> Date {
        try #require(calendar.date(from: DateComponents(
            year: 2026, month: month, day: day, hour: hour, minute: minute
        )))
    }

    /// Due since yesterday unless it was done more recently.
    func chore(
        _ title: String,
        doneDaysBefore now: Date,
        days: Int = 8,
        interval: Int = 7,
        minutes: Int = 5,
        every reminderMinutes: Int = 60,
        style: ReminderIntensityTier = .stickyLiveActivity
    ) -> ChoreTask {
        ChoreTask(
            householdID: household.id,
            title: title,
            intervalCount: interval,
            lastCompletedAt: now.addingTimeInterval(-Double(days) * 86_400),
            estimatedMinutes: minutes,
            nagIntervalMinutes: reminderMinutes,
            intensityTier: style,
            createdAt: now.addingTimeInterval(-90 * 86_400)
        )
    }

    func due(at now: Date, breaks: [VacationBreakWindow] = [], memberID: UUID? = nil) -> DueCalendar {
        DueCalendar(household: household, breaks: breaks, memberID: memberID, now: now, calendar: calendar)
    }

    func slots(
        _ chores: [ChoreTask],
        at now: Date,
        breaks: [VacationBreakWindow] = [],
        change: (inout ReminderOptions) -> Void = { _ in }
    ) -> [PlannedNagSlot] {
        var options = ReminderOptions()
        options.weeklySummary.isEnabled = false
        change(&options)
        return ReminderPlanner(chores: chores, due: due(at: now, breaks: breaks), options: options).slots()
    }

    func clock(_ date: Date) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }

    func clocks(_ slots: [PlannedNagSlot], on day: Date) -> [String] {
        slots.filter { calendar.isDate($0.fireDate, inSameDayAs: day) }.map { clock($0.fireDate) }
    }
}

@Suite("When reminders go out")
struct ReminderTimeTests {
    @Test("The gap doubles after three reminders")
    func backsOff() throws {
        let home = try SampleHome()
        let now = try home.date(11, 8)
        let slots = home.slots([home.chore("Dishes", doneDaysBefore: now)], at: now)
        #expect(home.clocks(slots, on: now) == ["8:30", "9:30", "10:30", "12:30", "14:30", "16:30", "18:30", "20:30"])
        #expect(slots.prefix(3).map(\.sequenceIndex) == [1, 2, 3])
    }

    @Test("Planning again later gives the same times")
    func timesDoNotDrift() throws {
        let home = try SampleHome()
        let morning = try home.date(11, 8)
        let chores = [home.chore("Dishes", doneDaysBefore: morning, every: 45)]
        let planned = home.slots(chores, at: morning) { $0.horizonHours = 48 }
        let plannedAgain = home.slots(chores, at: try home.date(11, 13, 7)) { $0.horizonHours = 43 }
        let later = try home.date(11, 13, 7)
        #expect(!plannedAgain.isEmpty)
        #expect(plannedAgain.map(\.id) == planned.filter { $0.fireDate > later }.map(\.id))
    }

    @Test("Daytime hours keep their clock time when the clocks change", arguments: [(3, 8), (11, 1)])
    func survivesClockChanges(month: Int, day: Int) throws {
        let home = try SampleHome()
        let dayBefore = try home.date(day, 12, month: month).addingTimeInterval(-24 * 3600)
        let chore = home.chore("Dishes", doneDaysBefore: dayBefore)
        let changeDay = home.due(at: dayBefore).day(1)
        let slots = home.slots([chore], at: dayBefore)

        #expect(home.clocks(slots, on: changeDay).first == "8:30")
        let hours = home.due(at: dayBefore).hours
        #expect(home.clock(hours.start(of: changeDay)) == "8:30")
        #expect(home.clock(hours.end(of: changeDay)) == "21:30")
        #expect(home.clock(hours.next(from: changeDay)) == "8:30")
        #expect(home.clock(hours.time(20 * 60, on: changeDay)) == "20:00")
    }

    @Test("A chore that was put off comes back exactly then")
    func waitsForPostponedChores() throws {
        let home = try SampleHome()
        let now = try home.date(11, 10)
        let chore = home.chore("Dishes", doneDaysBefore: now)
        chore.deferredUntilDate = try home.date(11, 12, 10)
        chore.pausedUntil = chore.deferredUntilDate
        #expect(home.clocks(home.slots([chore], at: now), on: now).prefix(4) == ["12:10", "13:10", "14:10", "16:10"])
    }

    @Test("A chore added today waits one interval first")
    func newChoresWait() throws {
        let home = try SampleHome()
        let now = try home.date(11, 10)
        let chore = home.chore("Dishes", doneDaysBefore: now)
        chore.createdAt = now
        #expect(home.clocks(home.slots([chore], at: now), on: now).first == "11:00")
    }

    @Test("Nothing goes out during a break, and chores that rested aren't due right after it")
    func respectsBreaks() throws {
        let home = try SampleHome()
        let now = try home.date(11, 10)
        let pause = VacationBreakWindow(startDate: try home.date(11, 12), endDate: try home.date(12, 18))
        let dueNow = home.chore("Dishes", doneDaysBefore: now, days: 8)
        let dueDuringBreak = home.chore("Towels", doneDaysBefore: now, days: 6, interval: 7)

        let slots = home.slots([dueNow, dueDuringBreak], at: now, breaks: [pause]) { $0.horizonHours = 72 }
        #expect(!slots.isEmpty)
        #expect(!slots.contains { pause.contains($0.fireDate) })
        #expect(home.clocks(slots.filter { $0.taskID == dueNow.id }, on: pause.endDate).first == "18:00")
        // One day was left when the break began, so it is due a day after the break.
        #expect(home.clocks(slots.filter { $0.taskID == dueDuringBreak.id }, on: pause.endDate).isEmpty)
    }

    @Test("Due dates after a break are the ones the home will have once it's over")
    func plansPastBreaks() throws {
        let home = try SampleHome()
        let now = try home.date(13, 16)
        let pause = VacationBreakWindow(startDate: try home.date(13, 17), endDate: try home.date(15, 20))
        func dueDays(of chore: ChoreTask) throws -> [Int] {
            let due = home.due(at: now, breaks: [pause])
            return try (15...19).filter { due.isDue(chore, at: try home.date($0, 21)) }
        }

        // Due on Friday at 10 PM. The break makes that Monday at 1 AM, so Sunday evening is too early.
        let lateOnFriday = home.chore("Bins", doneDaysBefore: try home.date(13, 22), days: 7)
        #expect(try dueDays(of: lateOnFriday) == [16, 17, 18, 19])
        // Done during the break, so its two days start when the break ends.
        let doneOnSaturday = home.chore("Plants", doneDaysBefore: try home.date(14, 9), days: 0, interval: 2)
        #expect(try dueDays(of: doneOnSaturday) == [17, 18, 19])
        // On set days nothing moves. The day that went by without it still counts.
        let everySaturday = home.chore("Porch", doneDaysBefore: try home.date(7, 10), days: 0)
        everySaturday.scheduleMode = .fixedCalendar
        everySaturday.fixedWeekdays = [7]
        #expect(try dueDays(of: everySaturday) == [15, 16, 17, 18, 19])
    }

    @Test("A chore on a timer isn't brought up until its time runs out")
    func staysQuietDuringTimers() throws {
        let home = try SampleHome()
        let now = try home.date(11, 9, 20)
        let dishes = home.chore("Dishes", doneDaysBefore: now)
        let trash = home.chore("Trash", doneDaysBefore: now)
        let end = try home.date(11, 9, 40)
        let slots = home.slots([dishes, trash], at: now) {
            $0.onTimer = ChoreOnTimer(choreID: dishes.id, end: end)
        }
        #expect(home.clocks(slots.filter { $0.taskID == dishes.id }, on: now).first == "10:30")
        #expect(home.clocks(slots.filter { $0.taskID == trash.id }, on: now).first == "9:30")
    }

    @Test("Days without opening the app still get one reminder each morning")
    func keepsMorningsAfterTheHorizon() throws {
        let home = try SampleHome()
        let now = try home.date(11, 10)
        let slots = home.slots([home.chore("Dishes", doneDaysBefore: now)], at: now) { $0.morningOnlyDays = 3 }
        for day in 13...15 {
            #expect(home.clocks(slots, on: try home.date(day, 12)) == ["8:30"])
        }
    }

    @Test("Never more notifications than the system keeps")
    func staysInsideTheBudget() throws {
        let home = try SampleHome()
        let now = try home.date(11, 7)
        let chores = (1...12).map { home.chore("Chore \($0)", doneDaysBefore: now, every: 15 + $0) }
        let whenever = ChoreTask(householdID: home.household.id, title: "Baseboards", scheduleMode: .flexibleWhenAble)
        let slots = home.slots(chores + [whenever], at: now) {
            $0.weeklySummary = OpenChoresDigestConfig(isEnabled: true, weekdays: [4], hour: 19, minute: 0)
            $0.morningOnlyDays = 5
        }
        #expect(slots.count == NagNotificationConstants.maxBudgetSlots)
        #expect(slots.contains { $0.isWeeklyDigestSummary })
        #expect(slots.contains { $0.fireDate > now.addingTimeInterval(4 * 86_400) })
        #expect(slots.map(\.fireDate) == slots.map(\.fireDate).sorted())
        #expect(Set(slots.map(\.id)).count == slots.count)
    }

    @Test("The badge number counts what is due by then")
    func countsWhatIsDue() throws {
        let home = try SampleHome()
        let now = try home.date(11, 10)
        let later = home.chore("Towels", doneDaysBefore: now)
        later.pausedUntil = try home.date(11, 15)
        let quiet = home.chore("Mail", doneDaysBefore: now)
        quiet.remindersEnabled = false
        let slots = home.slots([home.chore("Dishes", doneDaysBefore: now), later, quiet], at: now)
        #expect(slots.first?.dueCount == 2)
        #expect(slots.first { $0.fireDate >= later.pausedUntil ?? now }?.dueCount == 3)
    }
}

@Suite("Reminders that come close together")
struct ReminderGroupingTests {
    @Test("Small chores around the same time become one reminder")
    func combinesNearbyReminders() throws {
        let home = try SampleHome()
        let now = try home.date(11, 8)
        let chores = [
            home.chore("Trash", doneDaysBefore: now, minutes: 3),
            home.chore("Dishes", doneDaysBefore: now, minutes: 10, style: .cutoffSystemAlarm),
            home.chore("Litter box", doneDaysBefore: now, minutes: 5)
        ]
        #expect(home.clocks(home.slots(chores, at: now), on: now).filter { $0 == "8:30" }.count == 3)

        let first = try #require(home.slots(chores, at: now) { $0.groupsNearby = true }.first)
        // The most important one leads, then the shortest.
        #expect(first.bundledTaskTitles == ["Dishes", "Trash", "Litter box"])
        #expect(first.bundledTaskIDs == [chores[1].id, chores[0].id, chores[2].id])
        #expect(first.intensityTier == .cutoffSystemAlarm)
        #expect(first.estimatedMinutes == 18)
        let copy = NagSlotPlanner.notificationCopy(for: first, calendar: home.calendar)
        #expect(copy.title == "3 quick ones")
        #expect(copy.body.contains("Dishes, Trash"))
    }

    @Test("Reminders more than twenty minutes apart stay apart, and a chore never joins itself")
    func keepsDistantRemindersApart() throws {
        let home = try SampleHome()
        let now = try home.date(11, 10)
        let dishes = home.chore("Dishes", doneDaysBefore: now)
        dishes.pausedUntil = try home.date(11, 12)
        let trash = home.chore("Trash", doneDaysBefore: now)
        trash.pausedUntil = try home.date(11, 12, 25)
        let apart = home.slots([dishes, trash], at: now) { $0.groupsNearby = true }
        #expect(home.clocks(apart, on: now).prefix(4) == ["12:00", "12:25", "13:00", "13:25"])

        let often = home.chore("Litter box", doneDaysBefore: now, every: 15)
        often.pausedUntil = dishes.pausedUntil
        let alone = home.slots([often], at: now) { $0.groupsNearby = true }
        #expect(home.clocks(alone, on: now).prefix(4) == ["12:00", "12:15", "12:30", "13:00"])
        #expect(!alone.contains { $0.isGroup })
    }

    @Test("Nobody hears about a chore before the time they put it off to")
    func neverRemindsTooEarly() throws {
        let home = try SampleHome()
        let now = try home.date(11, 11, 45)
        let dishes = home.chore("Dishes", doneDaysBefore: now)
        dishes.pausedUntil = try home.date(11, 12)
        let trash = home.chore("Trash", doneDaysBefore: now)
        trash.pausedUntil = try home.date(11, 12, 10)
        let slots = home.slots([dishes, trash], at: now) { $0.groupsNearby = true }
        let named = slots.filter { $0.choreIDs.contains(trash.id) }
        #expect(named.allSatisfy { $0.fireDate >= trash.pausedUntil ?? .distantFuture })
        #expect(home.clocks(slots, on: now).prefix(3) == ["12:00", "12:10", "13:00"])
        #expect(slots.first { home.clock($0.fireDate) == "13:00" }?.isGroup == true)
    }

    @Test("A Live Activity that starts by itself replaces the first reminder")
    func leavesTheMorningToTheLiveActivity() throws {
        let home = try SampleHome()
        let now = try home.date(11, 20)
        let onActivity = home.chore("Dishes", doneDaysBefore: now)
        let other = home.chore("Mail", doneDaysBefore: now, style: .gentlePings)
        let start = try home.date(12, 8, 30)
        let slots = home.slots([onActivity, other], at: now) {
            $0.announcement = MorningAnnouncement(date: start, choreIDs: [onActivity.id])
        }
        #expect(slots.filter { $0.fireDate == start }.map(\.taskID) == [other.id])
        #expect(slots.contains { $0.taskID == onActivity.id && home.clock($0.fireDate) == "9:30" })
    }
}

@Suite("Alarms")
struct ChoreAlarmTests {
    @Test("Only chores with the alarm style ring, at their time, on the next day they are due")
    func ringsAtTheChosenTime() throws {
        let home = try SampleHome()
        let now = try home.date(11, 10)
        let alarm = home.chore("Trash", doneDaysBefore: now, style: .cutoffSystemAlarm)
        alarm.alarmCutoffMinutes = 20 * 60
        let sticky = home.chore("Dishes", doneDaysBefore: now)
        let upcoming = home.chore("Filter", doneDaysBefore: now, days: 4, style: .cutoffSystemAlarm)
        upcoming.alarmCutoffMinutes = 9 * 60

        let planned = ChoreAlarmPlanner.alarms(for: [alarm, sticky, upcoming], due: home.due(at: now))
        #expect(planned.map(\.choreID) == [alarm.id, upcoming.id])
        #expect(planned.map(\.date) == [try home.date(11, 20), try home.date(14, 9)])

        let evening = ChoreAlarmPlanner.alarms(for: [alarm], due: home.due(at: try home.date(11, 20, 1)))
        #expect(evening.map(\.date) == [try home.date(12, 20)])
    }

    @Test("Alarms wait for pauses and breaks, and ring only for the person whose turn it is")
    func respectsPausesAndTurns() throws {
        let home = try SampleHome()
        let now = try home.date(11, 10)
        let me = UUID(), partner = UUID()
        let chore = home.chore("Trash", doneDaysBefore: now, style: .cutoffSystemAlarm)
        chore.alarmCutoffMinutes = 12 * 60
        chore.pausedUntil = try home.date(11, 13, 15)
        #expect(
            ChoreAlarmPlanner.alarms(for: [chore], due: home.due(at: now)).map(\.date) == [try home.date(11, 13, 15)]
        )

        let pause = VacationBreakWindow(startDate: now, endDate: try home.date(13, 9))
        #expect(
            ChoreAlarmPlanner.alarms(for: [chore], due: home.due(at: now, breaks: [pause])).map(\.date)
                == [try home.date(13, 12)]
        )

        chore.assignmentMode = .assigned
        chore.assignedMemberIDs = [partner]
        #expect(ChoreAlarmPlanner.alarms(for: [chore], due: home.due(at: now, memberID: me)).isEmpty)
        #expect(ChoreAlarmPlanner.alarms(for: [chore], due: home.due(at: now, memberID: partner)).count == 1)

        chore.isArchived = true
        #expect(ChoreAlarmPlanner.alarms(for: [chore], due: home.due(at: now, memberID: partner)).isEmpty)
    }

    @Test("A notification takes the alarm's place without permission, and reminders keep clear of either")
    func fallsBackToANotification() throws {
        let home = try SampleHome()
        let now = try home.date(11, 8)
        let chore = home.chore("Trash", doneDaysBefore: now, style: .cutoffSystemAlarm)
        chore.alarmCutoffMinutes = 10 * 60 + 45
        let alarms = ChoreAlarmPlanner.alarms(for: [chore], due: home.due(at: now))

        let ringing = home.slots([chore], at: now) { $0.alarms = alarms }
        #expect(home.clocks(ringing, on: now).prefix(3) == ["8:30", "9:30", "12:30"])

        let silent = home.slots([chore], at: now) { $0.alarms = alarms; $0.alarmsCanRing = false }
        #expect(home.clocks(silent, on: now).prefix(4) == ["8:30", "9:30", "10:45", "12:30"])
        #expect(silent.filter(\.isAlarmTime).map(\.fireDate) == alarms.map(\.date))
    }
}

@Suite("What reminders say")
struct NotificationCopyTests {
    private func slot(
        turn: Int,
        day: Int = 0,
        minutes: Int = 5,
        firstStep: String = "",
        bundled: [String] = [],
        isWeekly: Bool = false,
        isAlarm: Bool = false
    ) -> PlannedNagSlot {
        PlannedNagSlot(
            taskID: UUID(),
            taskTitle: "Load the dishwasher",
            roomTitle: "Kitchen",
            fireDate: Date(timeIntervalSince1970: 1_794_000_000 + Double(day) * 86_400 + Double(turn) * 3600),
            sequenceIndex: turn,
            nagIntervalMinutes: 60,
            estimatedMinutes: minutes,
            intensityTier: .stickyLiveActivity,
            isWeeklyDigestSummary: isWeekly,
            bundledTaskTitles: bundled,
            firstStep: firstStep,
            bundledTaskIDs: bundled.map { _ in UUID() },
            isQuickBundle: !bundled.isEmpty && minutes <= 30,
            isAlarmTime: isAlarm
        )
    }

    @Test("A reminder is the chore's name and one short line that starts with how to begin")
    func namesTheChore() {
        let copy = NagSlotPlanner.notificationCopy(for: slot(turn: 1, firstStep: "Open the dishwasher"))
        #expect(copy.title == "Load the dishwasher")
        #expect(copy.body.hasSuffix("Open the dishwasher"))
        let again = NagSlotPlanner.notificationCopy(for: slot(turn: 1, firstStep: "Open the dishwasher"))
        #expect(copy == again)
        let second = NagSlotPlanner.notificationCopy(for: slot(turn: 2, firstStep: "Open the dishwasher"))
        #expect(second.body.contains("5 minutes"))
    }

    @Test("Lines are kind and in the app's own words")
    func usesTheAppsVoice() {
        let slots = (0..<12).flatMap { day in
            (1...12).flatMap { turn in
                [
                    slot(turn: turn, day: day),
                    slot(turn: turn, day: day, minutes: 45, firstStep: "Get the bucket"),
                    slot(turn: turn, day: day, minutes: 12, bundled: ["Dishes", "Trash", "Mail"]),
                    slot(turn: turn, day: day, minutes: 60, bundled: ["Dishes", "Trash", "Mail", "Floors", "Windows"]),
                    slot(turn: turn, day: day, bundled: ["Baseboards"], isWeekly: true),
                    slot(turn: turn, day: day, isAlarm: true)
                ]
            }
        }
        let unwanted = ["still", "waiting", "overdue", "task", "nag", "snooze", "!", "\u{2014}", "  "]
        for copy in slots.map({ NagSlotPlanner.notificationCopy(for: $0) }) {
            #expect(!copy.title.isEmpty && !copy.body.isEmpty)
            #expect(copy.body.count <= 120)
            for word in unwanted {
                #expect(!"\(copy.title) \(copy.body)".lowercased().contains(word))
            }
        }
    }

    @Test("The weekly summary never sounds urgent")
    func weeklySummary() {
        let one = NagSlotPlanner.notificationCopy(for: slot(turn: 1, bundled: ["Baseboards"], isWeekly: true))
        #expect(one.title == "1 chore for whenever you can")
        #expect(one.body == "Baseboards. No rush.")
        let many = NagSlotPlanner.notificationCopy(
            for: slot(turn: 1, bundled: ["Baseboards", "Pantry", "Garage", "Attic", "Closet"], isWeekly: true)
        )
        #expect(many.title == "5 chores for whenever you can")
        #expect(many.body.contains("2 more"))
    }

    @Test("A notification remembers its chores, and older ones can still be read")
    func payload() {
        let ids = [UUID(), UUID()]
        let group = ReminderPayload(choreIDs: ids)
        #expect(ReminderPayload(userInfo: group.userInfo) == group)
        #expect(group.route == .today)
        let old = ReminderPayload(userInfo: ["taskID": ids[0].uuidString, "sequenceIndex": 2])
        #expect(old.choreIDs == [ids[0]])
        #expect(old.route == .chore(ids[0]))
        #expect(ReminderPayload(userInfo: ["taskID": ids[0].uuidString, "isWeeklyDigestSummary": true]).route == .today)
    }
}

/// The look of the activities in these tests.
private let sampleLook = LiveActivityLook(
    presetRaw: ThemePreset.quietSanctuary.rawValue,
    overrides: ThemeColorOverrides(),
    prefersDark: nil,
    iconStyle: .autoTheme,
    boldsWordStarts: false
)

@Suite("Today's Live Activity")
@MainActor
struct TodayActivityTests {
    private func planner(
        _ home: SampleHome,
        _ chores: [ChoreTask],
        at now: Date,
        doneToday: Set<UUID> = [],
        capacity: DailyCapacity? = nil,
        mode: LiveActivityMode = .allDueToday,
        breaks: [VacationBreakWindow] = []
    ) -> TodayActivityPlanner {
        TodayActivityPlanner(
            chores: chores,
            doneToday: doneToday,
            due: home.due(at: now, breaks: breaks),
            capacity: capacity,
            mode: mode,
            timedChoreID: nil,
            look: sampleLook
        )
    }

    /// Marks a chore done the way a button on the Lock Screen does.
    private func finish(_ chore: ChoreTask, at now: Date) {
        chore.lastCompletedAt = now
        chore.pendingUndoCompletionID = UUID()
        chore.pendingUndoExpiresAt = now.addingTimeInterval(8)
    }

    @Test("Shows the chores the setting asks for, and only those that are due and want reminders")
    func picksChores() throws {
        let home = try SampleHome()
        let now = try home.date(11, 10)
        let sticky = home.chore("Dishes", doneDaysBefore: now)
        let alarm = home.chore("Trash", doneDaysBefore: now, style: .cutoffSystemAlarm)
        let gentle = home.chore("Mail", doneDaysBefore: now, style: .gentlePings)
        let quiet = home.chore("Plants", doneDaysBefore: now)
        quiet.remindersEnabled = false
        let notYet = home.chore("Filter", doneDaysBefore: now, days: 1)
        let whenever = ChoreTask(householdID: home.household.id, title: "Baseboards", scheduleMode: .flexibleWhenAble)
        let chores = [sticky, alarm, gentle, quiet, notYet, whenever]

        #expect(planner(home, chores, at: now, mode: .importantOnly).plan(following: nil)?.state.remainingCount == 2)
        let everything = try #require(planner(home, chores, at: now).plan(following: nil))
        #expect(everything.state.remainingCount == 3)
        #expect(everything.canStart)
        #expect(everything.staleDate == (try home.date(11, 21, 30)))
        #expect(planner(home, chores, at: now, mode: .off).plan(following: nil) == nil)
        #expect(planner(home, [notYet, whenever, quiet], at: now).plan(following: nil) == nil)
    }

    @Test("Leaves out what doesn't fit into today")
    func respectsTheCheckIn() throws {
        let home = try SampleHome()
        let now = try home.date(11, 10)
        let small = home.chore("Trash", doneDaysBefore: now, minutes: 3)
        let big = home.chore("Garage", doneDaysBefore: now, minutes: 90)
        big.energyLevelRaw = EnergyLevel.deepClean.rawValue
        let capacity = DailyCapacity(energy: .low, minutesAvailable: 10, checkedInAt: home.calendar.startOfDay(for: now))
        let state = planner(home, [big, small], at: now, capacity: capacity).plan(following: nil)?.state
        #expect(state?.chore?.id == small.id)
        #expect(state?.remainingCount == 1)
    }

    @Test("The first chore stays first until it's done, and comes back when that is undone")
    func keepsItsPlace() throws {
        let home = try SampleHome()
        let now = try home.date(11, 10)
        let first = home.chore("Dishes", doneDaysBefore: now, days: 9)
        let second = home.chore("Trash", doneDaysBefore: now, days: 8)
        var state = try #require(planner(home, [first, second], at: now).plan(following: nil)).state
        let started = try #require(state.chore?.id)
        let other = started == first.id ? second : first
        let current = started == first.id ? first : second

        // Much more pressing now, but someone may be about to press Done on the other one.
        other.lastCompletedAt = now.addingTimeInterval(-40 * 86_400)
        state = try #require(planner(home, [first, second], at: now).plan(following: state)).state
        #expect(state.chore?.id == started)

        let doneBefore = current.lastCompletedAt
        finish(current, at: now)
        let after = try #require(
            planner(home, [first, second], at: now, doneToday: [current.id]).plan(following: state)
        )
        #expect(after.state.chore?.id == other.id)
        #expect(after.state.justFinished?.id == current.id)
        #expect(after.state.doneCount == 1)
        #expect(after.staleDate == now.addingTimeInterval(TaskActionService.widgetUndoGraceSeconds))

        current.lastCompletedAt = doneBefore
        current.pendingUndoCompletionID = nil
        current.pendingUndoExpiresAt = nil
        let undone = try #require(planner(home, [first, second], at: now).plan(following: after.state))
        #expect(undone.state.chore?.id == current.id)
        #expect(undone.state.justFinished == nil)
    }

    @Test("Finishing the last chore ends the day's activity, and nothing starts for a finished day")
    func allDone() throws {
        let home = try SampleHome()
        let now = try home.date(11, 10)
        let chore = home.chore("Dishes", doneDaysBefore: now)
        finish(chore, at: now)
        let plan = try #require(planner(home, [chore], at: now, doneToday: [chore.id]).plan(following: nil))
        #expect(plan.isFinished)
        #expect(!plan.canStart)
        #expect(plan.state.doneCount == 1)
        #expect(plan.state.phase(isStale: false) == .allDone(undo: plan.state.justFinished))
        #expect(plan.state.phase(isStale: true) == .allDone(undo: nil))
        #expect(plan.state.route(isStale: false) == .today)
    }

    @Test("A short pause shows when it's over, and a longer one clears the Lock Screen")
    func pauses() throws {
        let home = try SampleHome()
        let now = try home.date(11, 10)
        let chore = home.chore("Dishes", doneDaysBefore: now)
        home.household.awayPauseUntil = try home.date(11, 13)
        let short = try #require(planner(home, [chore], at: now).plan(following: nil))
        #expect(short.state.phase(isStale: false) == .paused(until: try home.date(11, 13)))
        #expect(short.staleDate == (try home.date(11, 13)))
        #expect(!short.canStart)
        let shown = try #require(short.state.chore)
        #expect(short.state.phase(isStale: true) == .chore(shown, undo: nil))

        home.household.awayPauseUntil = try home.date(11, 14)
        #expect(planner(home, [chore], at: now).plan(following: nil) == nil)

        home.household.awayPauseUntil = nil
        let pause = VacationBreakWindow(startDate: try home.date(10, 9), endDate: try home.date(15, 9))
        #expect(planner(home, [chore], at: now, breaks: [pause]).plan(following: nil) == nil)
    }

    @Test("When the only chore left was put off for a little while, the activity waits for it")
    func waitsForPostponedChores() throws {
        let home = try SampleHome()
        let now = try home.date(11, 10)
        let later = home.chore("Dishes", doneDaysBefore: now)
        later.pausedUntil = try home.date(11, 12)
        later.deferredUntilDate = later.pausedUntil
        let other = home.chore("Trash", doneDaysBefore: now)
        #expect(planner(home, [later, other], at: now).plan(following: nil)?.state.chore?.id == other.id)

        let waiting = try #require(planner(home, [later], at: now).plan(following: nil))
        let shown = try #require(waiting.state.chore)
        #expect(waiting.state.phase(isStale: false) == .waiting(shown, until: try home.date(11, 12), undo: nil))
        #expect(waiting.state.phase(isStale: true) == .chore(shown, undo: nil))
        #expect(!waiting.canStart)

        // The other one gets done while this one waits. That can be taken back until the chores return.
        finish(other, at: now)
        let after = planner(home, [later, other], at: now, doneToday: [other.id]).plan(following: waiting.state)
        #expect(after?.staleDate == later.pausedUntil)
        #expect(after?.state.phase(isStale: false).undo?.id == other.id)
        #expect(after?.state.phase(isStale: true).undo == nil)

        later.pausedUntil = try home.date(12, 8, 30)
        later.deferredUntilDate = later.pausedUntil
        #expect(planner(home, [later], at: now).plan(following: nil) == nil)
    }

    @Test("Keeps to the daytime, and says goodnight by itself")
    func keepsToTheDaytime() throws {
        let home = try SampleHome()
        let noon = try home.date(11, 12)
        let chore = home.chore("Dishes", doneDaysBefore: noon)
        #expect(planner(home, [chore], at: try home.date(11, 2)).plan(following: nil) == nil)
        #expect(planner(home, [chore], at: try home.date(11, 7)).plan(following: nil)?.canStart == true)
        #expect(planner(home, [chore], at: try home.date(11, 21, 30)).plan(following: nil) == nil)
        let state = try #require(planner(home, [chore], at: noon).plan(following: nil)).state
        #expect(state.phase(isStale: true) == .dayOver)
    }

    @Test("The next morning's activity has the chores expected then")
    func morning() throws {
        let home = try SampleHome()
        let evening = try home.date(11, 20)
        let done = home.chore("Mail", doneDaysBefore: evening, days: 0)
        let dueTomorrow = home.chore("Towels", doneDaysBefore: evening, days: 6)
        let dueLater = home.chore("Filter", doneDaysBefore: evening, days: 3)
        let chores = [done, dueTomorrow, dueLater]
        let plan = try #require(
            planner(home, chores, at: evening, doneToday: [done.id]).morningPlan(hasActivityToday: true)
        )
        #expect(plan.start == (try home.date(12, 8, 30)))
        #expect(plan.staleDate == (try home.date(12, 21, 30)))
        #expect(plan.choreIDs == [dueTomorrow.id])
        #expect(plan.state.doneCount == 0)

        let early = try home.date(12, 6)
        let earlyPlanner = planner(home, chores, at: early)
        #expect(earlyPlanner.morningPlan(hasActivityToday: false)?.start == plan.start)
        #expect(earlyPlanner.morningPlan(hasActivityToday: true)?.start == (try home.date(13, 8, 30)))
        let pause = VacationBreakWindow(startDate: evening, endDate: try home.date(12, 12))
        #expect(planner(home, chores, at: evening, breaks: [pause]).morningPlan(hasActivityToday: true) == nil)
    }

    @Test("Every moment of the day has its own words")
    func words() throws {
        let noon = Date(timeIntervalSince1970: 1_794_000_000)
        var chore = TodayActivityState.Chore(
            id: UUID(), title: "Load the dishwasher", iconSymbol: "dishwasher.fill", room: .kitchen,
            minutes: 5, timerMinutes: 5, fill: 0, stage: .dueToday, firstStep: nil
        )
        var state = TodayActivityState(chore: chore, remainingCount: 3, doneCount: 1, look: sampleLook)
        #expect(state.totalCount == 4)
        #expect(state.words(for: .chore(chore, undo: nil)).title == "Load the dishwasher")
        #expect(state.words(for: .chore(chore, undo: nil)).facts == ["Kitchen", "5 min"])
        #expect(state.shortWords(for: .chore(chore, undo: nil)).facts == ["5 min", "3 left"])
        chore = TodayActivityState.Chore(
            id: chore.id, title: chore.title, iconSymbol: chore.iconSymbol, room: chore.room,
            minutes: 5, timerMinutes: 5, fill: 0, stage: .dueToday, firstStep: "Open the door"
        )
        #expect(state.words(for: .chore(chore, undo: nil)).facts == ["Start with: Open the door"])
        #expect(state.words(for: .waiting(chore, until: noon, undo: nil), now: noon).facts[0].hasPrefix("Back at "))
        #expect(state.words(for: .paused(until: noon)).facts == ["3 chores will be waiting."])
        #expect(state.words(for: .allDone(undo: nil)).facts == ["1 chore done. The rest of the day is yours."])
        #expect(state.words(for: .dayOver).title == "That's it for today")
        let waiting = state.shortWords(for: .waiting(chore, until: noon, undo: nil), now: noon)
        #expect(waiting.facts[0].hasPrefix("At "))
        #expect(waiting.spokenFacts.hasPrefix("Back at "))
        #expect(state.shortWords(for: .paused(until: noon)).facts[0].hasPrefix("Until "))
        #expect(state.shortWords(for: .allDone(undo: nil)).facts == ["1 chore done"])
        #expect(state.shortWords(for: .dayOver) == ActivityWords("That's it for today"))
        state.isOnTimer = true
        #expect(state.words(for: .chore(chore, undo: nil)).facts == ["On the timer now"])
        #expect(state.shortWords(for: .chore(chore, undo: nil)).facts == ["On the timer"])

        #expect(TodayActivityState.Phase.paused(until: noon).hasChoresLeft)
        #expect(!TodayActivityState.Phase.allDone(undo: nil).hasChoresLeft)
    }

    @Test("Content always fits, however long someone's titles are")
    func staysSmall() throws {
        let home = try SampleHome()
        let now = try home.date(11, 10)
        let chore = home.chore(String(repeating: "Very long 🧽 ", count: 400), doneDaysBefore: now)
        chore.firstStep = String(repeating: "Step ", count: 900)
        let state = try #require(planner(home, [chore], at: now).plan(following: nil)).state
        #expect(try JSONEncoder().encode(state).count < 3000)
    }
}

@Suite("A timer's Live Activity")
struct TimerActivityTests {
    private let start = Date(timeIntervalSince1970: 1_794_000_000)
    private var end: Date { start.addingTimeInterval(300) }

    private func state(_ phase: FocusTimerActivityState.Phase) -> FocusTimerActivityState {
        FocusTimerActivityState(
            choreTitle: "Load the dishwasher",
            iconSymbol: "dishwasher.fill",
            phase: phase,
            nextStep: "Add a tablet",
            look: sampleLook
        )
    }

    @Test("Says by itself that time is up")
    func runsOut() {
        let running = state(.running(start: start, end: end))
        #expect(running.face(isStale: false, now: start) == .running(start...end))
        #expect(running.words(for: .running(start...end)).facts == ["Next: Add a tablet"])
        #expect(running.face(isStale: true, now: start) == .timeIsUp)
        #expect(running.face(isStale: false, now: end) == .timeIsUp)
        #expect(running.words(for: .timeIsUp) == ActivityWords("Time's up", facts: ["Load the dishwasher"]))
    }

    @Test("A paused timer keeps its time, and a finished one says how long it took")
    func pausesAndFinishes() {
        let paused = FocusTimerActivityState.Phase.paused(secondsLeft: 90, fractionLeft: 0.3)
        #expect(state(paused).face(isStale: false) == .paused(secondsLeft: 90, fractionLeft: 0.3))
        #expect(state(.paused(secondsLeft: 0, fractionLeft: 0)).face(isStale: false) == .timeIsUp)
        let done = state(.done(minutesSpent: 5))
        #expect(done.face(isStale: true) == .done(minutes: 5))
        #expect(done.words(for: .done(minutes: 5)).facts == ["5 minutes on Load the dishwasher"])
    }

    @Test("Someone is at work until the timer is paused or runs out, and an hour later it counts as forgotten")
    func followsTheSession() {
        var session = FocusTimerSession(
            taskID: UUID(), taskTitle: "Dishes", iconSymbol: "sink.fill", room: .kitchen, minutes: 5, startedAt: start
        )
        #expect(session.work(at: start) == ChoreOnTimer(choreID: session.taskID, end: end))
        #expect(session.work(at: end) == nil)
        #expect(!session.isForgotten(at: end.addingTimeInterval(3000)))
        #expect(session.isForgotten(at: end.addingTimeInterval(4000)))
        session.pause(at: start.addingTimeInterval(60))
        #expect(session.work(at: start.addingTimeInterval(90)) == nil)
        #expect(!session.isForgotten(at: end.addingTimeInterval(4000)))
    }
}

@Suite("Colors in the Dynamic Island")
struct IslandColorTests {
    @Test(
        "Every theme can be read on black, whatever colors someone chose for a bright screen",
        arguments: ThemePreset.allCases
    )
    func staysLegible(preset: ThemePreset) {
        var look = sampleLook
        look.presetRaw = preset.rawValue
        look.prefersDark = false
        var themes = [look.themeOnBlack]
        look.overrides = ThemeColorOverrides(
            canvasBackgroundHex: "#FFFFFF",
            cardSurfaceHex: "#FAFAFA",
            primaryInkHex: "#101010",
            accentPrimaryHex: "#1B2A41",
            accentSecondaryHex: "#3A1010",
            freshColorHex: "#0B3D20",
            dueNowColorHex: "#4A2A00"
        )
        themes.append(look.themeOnBlack)
        for theme in themes {
            let colors = [
                theme.primaryInk, theme.secondaryInk, theme.accentPrimary, theme.freshColor, theme.warmingColor,
                theme.dueNowColor, theme.urgentColor
            ]
            for color in colors { #expect(Color.contrastRatio(between: color, and: .black) >= 4.4) }
        }
    }
}

@Suite("Catching up with changes")
@MainActor
struct LatestRequestRunnerTests {
    @Test("Everyone waits for work that started after they asked, and it isn't done more often than needed")
    func sharesPasses() async {
        var started: [Int] = []
        var finished: [Int] = []
        let runner = LatestRequestRunner<Int> { request in
            started.append(request)
            for _ in 0..<20 { await Task.yield() }
            finished.append(request)
        }

        let first = Task { await runner.run(1); return finished }
        while started.isEmpty { await Task.yield() }
        let second = Task { await runner.run(2); return finished }
        let third = Task { await runner.run(3); return finished }

        #expect(await first.value == [1])
        #expect(await second.value == [1, 3])
        #expect(await third.value == [1, 3])
        #expect(started == [1, 3])

        await runner.run(4)
        #expect(finished == [1, 3, 4])
    }
}
