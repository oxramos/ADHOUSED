import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Chores on set days")
@MainActor
struct SetDayTests {
    private let calendar = TestTime.london

    private func chore(
        weekdays: [Int] = [],
        dayOfMonth: Int? = nil,
        lastDone: String? = nil
    ) -> ChoreTask {
        ChoreTask(
            householdID: UUID(),
            title: "Bins out",
            scheduleMode: .fixedCalendar,
            fixedRuleKind: dayOfMonth == nil ? .weeklyDays : .monthlyDay,
            fixedWeekdays: weekdays,
            fixedDayOfMonth: dayOfMonth ?? 1,
            lastCompletedAt: lastDone.map { TestTime.date($0) }
        )
    }

    private func freshness(of chore: ChoreTask, at time: String) -> TaskFreshnessSnapshot {
        FreshnessCalculator.snapshot(for: chore, now: TestTime.date(time), calendar: calendar)
    }

    // December 1, 8, 15, 22 and 29 are Tuesdays in 2026.
    private let tuesday = 3
    private let friday = 6

    @Test("It's due on its day, from midnight on")
    func onItsDay() {
        let bins = chore(weekdays: [tuesday], lastDone: "2026-12-15 08:00")
        let monday = freshness(of: bins, at: "2026-12-21 23:59")
        #expect(!monday.isActionableToday)
        #expect(monday.stage == .warming)
        #expect(monday.dueDate == TestTime.date("2026-12-22"))

        let itsDay = freshness(of: bins, at: "2026-12-22 00:00")
        #expect(itsDay.isActionableToday)
        #expect(itsDay.stage == .dueToday)
        #expect(itsDay.dueDate == TestTime.date("2026-12-22"))
    }

    @Test("Once its day has passed it stays due, since that day")
    func dayPassed() {
        let bins = chore(weekdays: [tuesday], lastDone: "2026-12-15 08:00")
        let snapshot = freshness(of: bins, at: "2026-12-24 12:00")
        #expect(snapshot.isActionableToday)
        #expect(snapshot.stage == .needsAttentionNow)
        #expect(snapshot.dueDate == TestTime.date("2026-12-22"))
    }

    @Test("Missing several days doesn't pile up: it's due once, since the first of them")
    func severalMissed() {
        let bins = chore(weekdays: [tuesday, friday], lastDone: "2026-12-11 08:00")
        let snapshot = freshness(of: bins, at: "2026-12-24 12:00")
        #expect(snapshot.isActionableToday)
        #expect(snapshot.dueDate == TestTime.date("2026-12-15"))

        bins.lastCompletedAt = TestTime.date("2026-12-24 12:00")
        #expect(freshness(of: bins, at: "2026-12-24 12:05").dueDate == TestTime.date("2026-12-25"))
    }

    @Test("Doing it a day early doesn't count for its day")
    func dayEarly() {
        let bins = chore(weekdays: [tuesday], lastDone: "2026-12-21 20:00")
        #expect(!freshness(of: bins, at: "2026-12-21 21:00").isActionableToday)
        #expect(freshness(of: bins, at: "2026-12-22 08:00").isActionableToday)
    }

    @Test("Done today, it's fresh even if tomorrow is one of its days too")
    func doneToday() {
        let bins = chore(weekdays: Array(1...7), lastDone: "2026-12-24 08:00")
        let snapshot = freshness(of: bins, at: "2026-12-24 12:00")
        #expect(snapshot.stage == .fresh)
        #expect(snapshot.batteryFill == 1)
        #expect(snapshot.dueDate == TestTime.date("2026-12-25"))
    }

    @Test("A new chore whose day was earlier this week is due right away")
    func neverDone() {
        let snapshot = freshness(of: chore(weekdays: [tuesday]), at: "2026-12-24 12:00")
        #expect(snapshot.isActionableToday)
        #expect(snapshot.dueDate == TestTime.date("2026-12-22"))
    }

    @Test("A new chore that was told to start later waits for its next day")
    func startsLater() {
        let bins = chore(weekdays: [tuesday])
        bins.freshnessAnchorDate = TestTime.noon
        let snapshot = freshness(of: bins, at: "2026-12-24 12:00")
        #expect(!snapshot.isActionableToday)
        #expect(snapshot.dueDate == TestTime.date("2026-12-29"))
    }

    @Test("A day of the month comes back every month", arguments: [
        ("2026-12-14 12:00", "2026-12-15", false),
        ("2026-12-15 12:00", "2026-12-15", true),
        ("2026-12-31 12:00", "2026-12-15", true),
        ("2027-02-02 12:00", "2026-12-15", true)
    ])
    func dayOfMonth(time: String, dueDate: String, isDue: Bool) {
        let snapshot = freshness(of: chore(dayOfMonth: 15, lastDone: "2026-11-15 10:00"), at: time)
        #expect(snapshot.isActionableToday == isDue)
        #expect(snapshot.dueDate == TestTime.date(dueDate))
    }

    @Test("Paying the rent on the 1st of December is done until the 1st of January")
    func acrossYears() {
        let rent = chore(dayOfMonth: 1, lastDone: "2026-12-03 10:00")
        let snapshot = freshness(of: rent, at: "2026-12-24 12:00")
        #expect(!snapshot.isActionableToday)
        #expect(snapshot.dueDate == TestTime.date("2027-01-01"))
    }

    @Test("Postponed to tomorrow, it isn't due today")
    func postponed() {
        let bins = chore(weekdays: [5], lastDone: "2026-12-17 08:00")
        #expect(freshness(of: bins, at: "2026-12-24 12:00").isActionableToday)
        bins.deferredUntilDate = TestTime.date("2026-12-25 08:30")
        let snapshot = freshness(of: bins, at: "2026-12-24 12:00")
        #expect(!snapshot.isActionableToday)
        #expect(snapshot.dueDate == TestTime.date("2026-12-25 08:30"))
    }

    // MARK: The days themselves

    @Test("Finds the latest and the next day of a month", arguments: [
        ("2026-12-24 12:00", 24, "2026-12-24", "2027-01-24"),
        ("2026-12-24 12:00", 25, "2026-11-25", "2026-12-25"),
        ("2027-03-01 00:00", 28, "2027-02-28", "2027-03-28"),
        ("2027-01-15 12:00", 16, "2026-12-16", "2027-01-16")
    ])
    func monthDays(time: String, day: Int, latest: String, next: String) {
        let days = SetDays(rule: .dayOfMonth(day), calendar: calendar)
        #expect(days.latest(upTo: TestTime.date(time)) == TestTime.date(latest))
        #expect(days.next(after: TestTime.date(time)) == TestTime.date(next))
    }

    @Test("Finds the latest and the next weekday", arguments: [
        (Set([3]), "2026-12-22", "2026-12-29"),
        (Set([5]), "2026-12-24", "2026-12-31"),
        (Set([6, 3]), "2026-12-22", "2026-12-25"),
        (Set(1...7), "2026-12-24", "2026-12-25")
    ])
    func weekdays(weekdays: Set<Int>, latest: String, next: String) {
        let days = SetDays(rule: .weekdays(weekdays), calendar: calendar)
        #expect(days.latest(upTo: TestTime.noon) == TestTime.date(latest))
        #expect(days.next(after: TestTime.noon) == TestTime.date(next))
    }
}
