import Foundation
import Testing
@testable import ADHOUSEDCore

/// Days with 23 or 25 hours. In London the clocks go forward on March 29 and back on October 25, 2026.
@Suite("When the clocks change")
@MainActor
struct DaylightSavingTests {
    private let london = TestTime.london

    private func freshness(of chore: ChoreTask, at time: String, in calendar: Calendar) -> TaskFreshnessSnapshot {
        FreshnessCalculator.snapshot(for: chore, now: TestTime.date(time, in: calendar), calendar: calendar)
    }

    @Test("A daily chore done late in the evening is due the next day", arguments: [
        ("2026-03-28 23:30", "2026-03-29 08:00"),
        ("2026-10-24 23:30", "2026-10-25 08:00")
    ])
    func daily(done: String, nextMorning: String) {
        let chore = ChoreTask(householdID: UUID(), title: "Dishes", intervalCount: 1, lastCompletedAt: TestTime.date(done))
        #expect(freshness(of: chore, at: nextMorning, in: london).isActionableToday)
    }

    @Test("A weekly chore done right after midnight is due on the same weekday, not a day early or late", arguments: [
        ("2026-03-26 00:15", "2026-04-02 00:15", "2026-04-01 22:00"),
        ("2026-10-22 00:15", "2026-10-29 00:15", "2026-10-28 13:00")
    ])
    func weekly(done: String, due: String, dayBefore: String) {
        let chore = ChoreTask(householdID: UUID(), title: "Bedding", intervalCount: 7, lastCompletedAt: TestTime.date(done))
        let snapshot = freshness(of: chore, at: dayBefore, in: london)
        #expect(snapshot.dueDate == TestTime.date(due))
        #expect(FreshnessCalculator.snapshot(for: chore, now: snapshot.dueDate, calendar: london).rawFreshnessRatio == 0)
    }

    @Test("Set days begin at midnight", arguments: [("2026-03-29", "2026-04-05"), ("2026-10-25", "2026-11-01")])
    func setDays(sunday: String, nextSunday: String) {
        let days = SetDays(rule: .weekdays([1]), calendar: london)
        #expect(days.latest(upTo: TestTime.date(sunday + " 23:59")) == TestTime.date(sunday))
        #expect(days.next(after: TestTime.date(sunday + " 23:59")) == TestTime.date(nextSunday))
        #expect(days.next(after: TestTime.date(sunday).addingTimeInterval(-1)) == TestTime.date(sunday))
    }

    @Test("Where midnight doesn't exist that day, the day begins at 1 AM", arguments: [
        ("America/Havana", "2026-03-08 01:00", 1),
        ("Africa/Cairo", "2026-04-24 01:00", 6)
    ])
    func missingMidnight(timeZone: String, beginning: String, weekday: Int) {
        let calendar = TestTime.calendar(in: timeZone)
        let start = TestTime.date(beginning, in: calendar)
        let days = SetDays(rule: .weekdays([weekday]), calendar: calendar)
        #expect(days.next(after: start.addingTimeInterval(-.days(3))) == start)
        #expect(days.latest(upTo: start.addingTimeInterval(.hours(20))) == start)
        #expect(calendar.time(atMinute: 8 * 60 + 30, after: start) == start.addingTimeInterval(.hours(7.5)))
        #expect(calendar.startOfDay(1, after: start.addingTimeInterval(-60)) == start)
    }

    @Test("Tomorrow morning is at half past eight by the new time", arguments: ["2026-03-28 21:00", "2026-10-24 21:00"])
    func tomorrowMorning(evening: String) {
        let now = TestTime.date(evening)
        let time = TaskActionService.resolveSnoozeDate(.tomorrowMorning, household: nil, now: now, calendar: london)
        let clock = london.dateComponents([.weekday, .hour, .minute], from: time)
        #expect(clock == DateComponents(hour: 8, minute: 30, weekday: 1))
    }

    @Test("A break of whole days moves chores on by whole days", arguments: [
        ("2026-03-27", "2026-03-30", "2026-03-26 00:10", "2026-03-29 00:10"),
        ("2026-10-23", "2026-10-26", "2026-10-22 23:50", "2026-10-25 23:50")
    ])
    func breaks(start: String, end: String, anchor: String, moved: String) {
        let stretch = DateInterval(start: TestTime.date(start), end: TestTime.date(end))
        #expect(BreakTime.anchor(TestTime.date(anchor), after: stretch, calendar: london) == TestTime.date(moved))
    }

    @Test("Doing some of a daily chore brings it back tomorrow morning")
    func doneInPart() throws {
        let phone = try TestPhone(ownsHome: true)
        try phone.setUp(chores: ["Dishes"])
        let dishes = try #require(try phone.chore("Dishes"))
        dishes.intervalCount = 1
        let now = TestTime.date("2026-03-28 20:00")
        try phone.act(at: now) { context, now in
            try TaskActionService.completeTaskPartially(
                taskID: dishes.id, byMemberID: nil, in: context, now: now, calendar: london
            )
        }
        #expect(dishes.deferredUntilDate == TestTime.date("2026-03-29 08:30"))
        #expect(!freshness(of: dishes, at: "2026-03-28 23:00", in: london).isActionableToday)
        #expect(freshness(of: dishes, at: "2026-03-29 09:00", in: london).isActionableToday)
    }

    @Test("A fresh start brings chores back in the morning on every one of the coming days")
    func freshStart() throws {
        let phone = try TestPhone(ownsHome: true)
        try phone.setUp(chores: ["Bath", "Dishes", "Floor", "Glass", "Oven"])
        try phone.act(at: TestTime.date("2026-10-24 12:00")) { context, now in
            try TaskActionService.performFreshStart(maxPerDay: 1, in: context, now: now, calendar: london)
        }
        let mornings = ["2026-10-25 08:30", "2026-10-26 08:30", "2026-10-27 08:30", "2026-10-28 08:30"]
        #expect(try phone.chores.compactMap(\.deferredUntilDate).sorted() == mornings.map { TestTime.date($0) })
        for chore in try phone.chores {
            guard let morning = chore.deferredUntilDate else { continue }
            let dayBefore = london.startOfDay(-1, after: morning).addingTimeInterval(.hours(20))
            #expect(!FreshnessCalculator.snapshot(for: chore, now: dayBefore, calendar: london).isActionableToday)
            #expect(FreshnessCalculator.snapshot(for: chore, now: morning, calendar: london).isActionableToday)
        }
    }
}
