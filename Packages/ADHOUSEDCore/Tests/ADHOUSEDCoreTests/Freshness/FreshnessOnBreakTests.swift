import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Chores during a break")
@MainActor
struct FreshnessOnBreakTests {
    private let calendar = TestTime.london
    private let week = VacationBreakWindow(
        startDate: TestTime.date("2026-12-14 08:00"),
        endDate: TestTime.date("2026-12-21 08:00")
    )

    private func freshness(of chore: ChoreTask, at time: String, during pause: VacationBreakWindow) -> TaskFreshnessSnapshot {
        FreshnessCalculator.snapshot(
            for: chore,
            now: TestTime.date(time),
            activeVacationBreak: pause,
            calendar: calendar
        )
    }

    private func vacuuming(lastDone: String?) -> ChoreTask {
        ChoreTask(
            householdID: UUID(),
            title: "Vacuum",
            intervalCount: 7,
            lastCompletedAt: lastDone.map { TestTime.date($0) },
            createdAt: TestTime.date("2026-12-01")
        )
    }

    @Test("Nothing is due, whatever the schedule says", arguments: ScheduleMode.allCases)
    func nothingIsDue(mode: ScheduleMode) {
        let chore = vacuuming(lastDone: "2026-12-01 10:00")
        chore.scheduleMode = mode
        let snapshot = freshness(of: chore, at: "2026-12-16 12:00", during: week)
        #expect(!snapshot.isActionableToday)
        #expect(!snapshot.isOpenFlexiblePickup)
        #expect(snapshot.isDeferredPastToday)
        #expect(snapshot.dueDate == week.endDate)
        #expect(freshness(of: chore, at: "2026-12-21 08:00", during: week).isDeferredPastToday == false)
    }

    @Test("A chore stays as fresh as it was when the break began")
    func standsStill() {
        let chore = vacuuming(lastDone: "2026-12-12 08:00")
        let atTheStart = freshness(of: chore, at: "2026-12-14 08:00", during: week)
        let later = freshness(of: chore, at: "2026-12-20 20:00", during: week)
        #expect(later == atTheStart)
        #expect(later.batteryFill > 0.7)
    }

    @Test("It's due later by as long as it waits")
    func dueLater() {
        let twoDaysIn = vacuuming(lastDone: "2026-12-12 08:00")
        #expect(freshness(of: twoDaysIn, at: "2026-12-16 12:00", during: week).dueDate == TestTime.date("2026-12-26 08:00"))
        let doneOnTheBreak = vacuuming(lastDone: "2026-12-15 18:00")
        #expect(
            freshness(of: doneOnTheBreak, at: "2026-12-16 12:00", during: week).dueDate == TestTime.date("2026-12-28 08:00")
        )
        #expect(freshness(of: vacuuming(lastDone: nil), at: "2026-12-16 12:00", during: week).dueDate == week.endDate)
    }

    @Test("When a break doesn't stop the clock, chores go on getting less fresh")
    func clockGoesOn() {
        var pause = week
        pause.freezeChoreDecay = false
        let chore = vacuuming(lastDone: "2026-12-12 08:00")
        let snapshot = freshness(of: chore, at: "2026-12-20 08:00", during: pause)
        #expect(snapshot.rawFreshnessRatio < 0)
        #expect(!snapshot.isActionableToday)
        #expect(snapshot.dueDate == week.endDate)
    }

    @Test("A chore that's paused for longer than the break comes back when its own pause ends")
    func ownPause() {
        let chore = vacuuming(lastDone: "2026-12-01 10:00")
        chore.pausedUntil = TestTime.date("2026-12-23 09:00")
        #expect(freshness(of: chore, at: "2026-12-16 12:00", during: week).dueDate == TestTime.date("2026-12-23 09:00"))
    }

    // MARK: What a break takes from chores

    private func pause(_ start: String, _ end: String, stopsClock: Bool = true) -> VacationBreakWindow {
        VacationBreakWindow(startDate: TestTime.date(start), endDate: TestTime.date(end), freezeChoreDecay: stopsClock)
    }

    private func stretch(_ start: String, _ end: String) -> DateInterval {
        DateInterval(start: TestTime.date(start), end: TestTime.date(end))
    }

    @Test("The same vacation planned by two people counts once")
    func overlapping() {
        let stretches = BreakTime.stretches(
            of: [pause("2026-12-03", "2026-12-08"), pause("2026-12-01", "2026-12-06"), pause("2026-12-02", "2026-12-04")],
            besides: [],
            until: TestTime.noon
        )
        #expect(stretches == [stretch("2026-12-01", "2026-12-06"), stretch("2026-12-06", "2026-12-08")])
    }

    @Test("Time that also belongs to a break that's still on counts when that one ends")
    func stillOn() {
        let ended = [pause("2026-12-01", "2026-12-10")]
        let now = TestTime.date("2026-12-11")
        let longer = pause("2026-12-05", "2026-12-20")
        #expect(BreakTime.stretches(of: ended, besides: [longer], until: now) == [stretch("2026-12-01", "2026-12-05")])
        let around = pause("2026-11-20", "2026-12-20")
        #expect(BreakTime.stretches(of: ended, besides: [around], until: now).isEmpty)
        let planned = pause("2026-12-23", "2026-12-26")
        #expect(BreakTime.stretches(of: ended, besides: [planned], until: now) == [stretch("2026-12-01", "2026-12-10")])
    }

    @Test("A break ended early only counts up to then, and breaks that don't stop the clock don't count")
    func endedEarly() {
        let early = [pause("2026-12-22", "2026-12-28")]
        #expect(BreakTime.stretches(of: early, besides: [], until: TestTime.noon) == [stretch("2026-12-22", "2026-12-24 12:00")])
        let slip = [pause("2026-12-24 12:00", "2026-12-28")]
        #expect(BreakTime.stretches(of: slip, besides: [], until: TestTime.noon).isEmpty)
        let ticking = [pause("2026-12-01", "2026-12-10", stopsClock: false)]
        #expect(BreakTime.stretches(of: ticking, besides: [], until: TestTime.noon).isEmpty)
    }
}
