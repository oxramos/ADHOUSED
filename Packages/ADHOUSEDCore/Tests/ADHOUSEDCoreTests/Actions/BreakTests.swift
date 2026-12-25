import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Breaks")
@MainActor
struct BreakTests {
    private let phone: TestPhone
    private let plants: ChoreTask
    private let lastWatered = TestTime.date("2026-12-10 10:00")
    /// Four days off.
    private let trip = VacationBreakWindow(
        title: "Trip",
        startDate: TestTime.date("2026-12-12 09:00"),
        endDate: TestTime.date("2026-12-16 09:00")
    )

    init() throws {
        phone = try .alone(with: ["Plants"])
        plants = try phone.find("Plants")
        try phone.edit("Plants", at: lastWatered) { $0.lastCompletedAt = lastWatered }
    }

    private func plan(_ pause: VacationBreakWindow, at time: String = "2026-12-11 12:00") throws {
        try phone.act(at: TestTime.date(time)) { context, now in
            try TaskActionService.scheduleVacationBreak(pause, in: context, preferences: phone.preferences, now: now)
        }
    }

    /// What the app does whenever it comes to the front.
    private func catchUp(at time: String) throws {
        try phone.act(at: TestTime.date(time)) { context, now in
            try TaskActionService.reconcileElapsedVacationBreaks(in: context, preferences: phone.preferences, now: now)
        }
    }

    // MARK: Afterwards

    @Test("Chores carry on after a break as if it hadn't been there")
    func carryOn() throws {
        try plan(trip)
        try catchUp(at: "2026-12-15 12:00")
        #expect(plants.freshnessAnchorDate == nil)
        #expect(phone.preferences.vacationBreaks == [trip])

        let lastEdit = plants.updatedAt
        try catchUp(at: "2026-12-17 12:00")
        #expect(plants.freshnessAnchorDate == TestTime.date("2026-12-14 10:00"))
        #expect(plants.lastCompletedAt == lastWatered)
        #expect(phone.preferences.vacationBreaks.isEmpty)
        // Every iPhone in the home does this by itself, so it isn't an edit.
        #expect(plants.updatedAt == lastEdit)

        try catchUp(at: "2026-12-18 12:00")
        #expect(plants.freshnessAnchorDate == TestTime.date("2026-12-14 10:00"))
    }

    @Test("A break during which chores go on doesn't move them")
    func choresGoOn() throws {
        var quiet = trip
        quiet.freezeChoreDecay = false
        try plan(quiet)
        try catchUp(at: "2026-12-17 12:00")
        #expect(plants.freshnessAnchorDate == nil)
        #expect(phone.preferences.vacationBreaks.isEmpty)
    }

    @Test("A chore done on the break is fresh from its end, and one that was never done is due again")
    func doneOnTheBreak() throws {
        try phone.edit("Plants", at: TestTime.date("2026-12-13 10:00")) { $0.lastCompletedAt = TestTime.date("2026-12-13 10:00") }
        phone.context.insert(ChoreTask(
            householdID: plants.householdID,
            title: "Windows",
            intervalCount: 30,
            createdAt: TestTime.date("2026-12-01 10:00")
        ))
        phone.context.insert(ChoreTask(
            householdID: plants.householdID,
            title: "Added on the break",
            createdAt: TestTime.date("2026-12-14 10:00")
        ))
        try plan(trip)
        try catchUp(at: "2026-12-17 12:00")

        #expect(plants.freshnessAnchorDate == trip.endDate)
        let windows = FreshnessCalculator.snapshot(
            for: try phone.find("Windows"),
            now: TestTime.date("2026-12-17 12:00"),
            calendar: TestTime.london
        )
        #expect(windows.isActionableToday)
        #expect(windows.dueDate == trip.endDate)
        #expect(try phone.find("Added on the break").freshnessAnchorDate == nil)
    }

    @Test("Chores on set days and those for whenever someone can don't move")
    func setDaysStay() throws {
        for mode in [ScheduleMode.fixedCalendar, .flexibleWhenAble] {
            try phone.edit("Plants", at: TestTime.date("2026-12-10 11:00")) { $0.scheduleMode = mode }
            try plan(trip)
            try catchUp(at: "2026-12-17 12:00")
            #expect(plants.freshnessAnchorDate == nil)
        }
    }

    // MARK: Changing one

    @Test("Ending a break early moves chores by the time that has passed")
    func endingEarly() throws {
        try plan(trip)
        try phone.act(at: TestTime.date("2026-12-14 09:00")) { context, now in
            try TaskActionService.endActiveVacationBreakEarly(in: context, preferences: phone.preferences, now: now)
        }
        #expect(plants.freshnessAnchorDate == TestTime.date("2026-12-12 10:00"))
        #expect(phone.preferences.vacationBreaks.isEmpty)
        try catchUp(at: "2026-12-17 12:00")
        #expect(plants.freshnessAnchorDate == TestTime.date("2026-12-12 10:00"))
    }

    @Test("Calling off a break that hasn't begun changes nothing")
    func callingOff() throws {
        try plan(trip)
        try phone.act(at: TestTime.date("2026-12-11 18:00")) { context, now in
            try TaskActionService.removeVacationBreak(id: trip.id, in: context, preferences: phone.preferences, now: now)
        }
        #expect(phone.preferences.vacationBreaks.isEmpty)
        try catchUp(at: "2026-12-17 12:00")
        #expect(plants.freshnessAnchorDate == nil)
    }

    @Test("Planning a break again with other dates replaces it, and breaks stay in order")
    func changingDates() throws {
        let later = VacationBreakWindow(
            startDate: TestTime.date("2026-12-30 09:00"),
            endDate: TestTime.date("2027-01-02 09:00")
        )
        try plan(later)
        try plan(trip)
        #expect(phone.preferences.vacationBreaks == [trip, later])
        var longer = trip
        longer.endDate = TestTime.date("2026-12-18 09:00")
        try plan(longer)
        #expect(phone.preferences.vacationBreaks == [longer, later])
    }

    @Test("Planning a new break settles the last one first")
    func settlesTheLastOne() throws {
        try plan(trip)
        let next = VacationBreakWindow(
            startDate: TestTime.date("2026-12-20 09:00"),
            endDate: TestTime.date("2026-12-22 09:00")
        )
        try plan(next, at: "2026-12-18 12:00")
        #expect(phone.preferences.vacationBreaks == [next])
        #expect(plants.freshnessAnchorDate == TestTime.date("2026-12-14 10:00"))
    }

    @Test("Turning reminders back on ends the break and a pause for the whole home")
    func remindersOn() throws {
        try plan(trip)
        let now = TestTime.date("2026-12-13 09:00")
        try phone.act(at: now) { context, now in
            try TaskActionService.pauseReminders(scope: .entireHousehold, durationMinutes: 600, in: context, now: now)
            try TaskActionService.clearAwayPause(in: context, preferences: phone.preferences, now: now)
        }
        #expect(try phone.home?.awayPauseUntil == nil)
        #expect(phone.preferences.vacationBreaks.isEmpty)
        #expect(plants.freshnessAnchorDate == TestTime.date("2026-12-11 10:00"))
    }

    @Test("The pause that version 1 kept with a break goes together with it")
    func pauseFromVersion1() throws {
        phone.preferences.vacationBreaks = [trip]
        let home = try #require(try phone.home)
        home.awayPauseUntil = trip.endDate
        try phone.act(at: TestTime.date("2026-12-13 09:00")) { context, now in
            try TaskActionService.endActiveVacationBreakEarly(in: context, preferences: phone.preferences, now: now)
        }
        #expect(home.awayPauseUntil == nil)
    }

    // MARK: Two at once

    @Test("When two people planned the same vacation, the time counts once")
    func sameVacationTwice() throws {
        let theirs = VacationBreakWindow(
            startDate: TestTime.date("2026-12-12 12:00"),
            endDate: TestTime.date("2026-12-17 09:00")
        )
        try plan(trip)
        try plan(theirs)
        // Mine is over, but the home is still on theirs.
        try catchUp(at: "2026-12-16 12:00")
        #expect(phone.preferences.vacationBreaks == [theirs])
        try catchUp(at: "2026-12-18 12:00")
        #expect(plants.freshnessAnchorDate == TestTime.date("2026-12-15 10:00"))
    }

    @Test("Time in several breaks", arguments: [
        // One after the other
        (["12-01", "12-03", "12-05", "12-06"], ["12-01", "12-03", "12-05", "12-06"]),
        // Overlapping
        (["12-01", "12-05", "12-03", "12-07"], ["12-01", "12-05", "12-05", "12-07"]),
        // One inside the other
        (["12-01", "12-07", "12-03", "12-05"], ["12-01", "12-07"]),
        // The same twice
        (["12-01", "12-03", "12-01", "12-03"], ["12-01", "12-03"])
    ])
    func stretches(breaks: [String], expected: [String]) {
        func spans(_ days: [String]) -> [DateInterval] {
            let dates = days.map { TestTime.date("2026-\($0)") }
            return stride(from: 0, to: dates.count, by: 2).map { DateInterval(start: dates[$0], end: dates[$0 + 1]) }
        }
        let windows = spans(breaks).map { VacationBreakWindow(startDate: $0.start, endDate: $0.end) }
        #expect(BreakTime.stretches(of: windows, besides: [], until: TestTime.noon) == spans(expected))
        #expect(BreakTime.stretches(of: windows.reversed(), besides: [], until: TestTime.noon) == spans(expected))
    }

    @Test("A break that ended right after it began is a slip of the finger")
    func slip() {
        let now = trip.startDate.addingTimeInterval(20)
        #expect(BreakTime.stretches(of: [trip], besides: [], until: now).isEmpty)
    }

    @Test("Whole days stay whole days when the clocks change during a break")
    func clockChange() {
        // Clocks in London go forward on March 28, 2027.
        let days = DateInterval(start: TestTime.date("2027-03-26 08:00"), end: TestTime.date("2027-03-30 08:00"))
        let anchor = BreakTime.anchor(TestTime.date("2027-03-20 19:00"), after: days, calendar: TestTime.london)
        #expect(anchor == TestTime.date("2027-03-24 19:00"))
    }
}
