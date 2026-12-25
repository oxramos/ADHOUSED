import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Chores that come back some days after they're done")
@MainActor
struct IntervalTests {
    private let calendar = TestTime.london

    private func chore(every days: Int, lastDone: String?) -> ChoreTask {
        ChoreTask(
            householdID: UUID(),
            title: "Wash bedsheets",
            intervalCount: days,
            lastCompletedAt: lastDone.map { TestTime.date($0) }
        )
    }

    private func freshness(of chore: ChoreTask, at time: String) -> TaskFreshnessSnapshot {
        FreshnessCalculator.snapshot(for: chore, now: TestTime.date(time), calendar: calendar)
    }

    @Test("Right after it's done, a chore is as fresh as can be")
    func justDone() {
        let snapshot = freshness(of: chore(every: 7, lastDone: "2026-12-10 09:00"), at: "2026-12-10 09:00")
        #expect(snapshot.stage == .fresh)
        #expect(snapshot.batteryFill == 1)
        #expect(!snapshot.isActionableToday)
        #expect(snapshot.dueDate == TestTime.date("2026-12-17 09:00"))
    }

    @Test("Freshness fades until the chore is due", arguments: [
        ("2026-12-13 09:00", FreshnessStage.fresh),
        ("2026-12-15 09:00", .warming),
        ("2026-12-17 00:10", .dueToday),
        ("2026-12-17 23:50", .needsAttentionNow),
        ("2026-12-19 09:00", .needsAttentionNow)
    ])
    func fading(time: String, stage: FreshnessStage) {
        let snapshot = freshness(of: chore(every: 7, lastDone: "2026-12-10 09:00"), at: time)
        #expect(snapshot.stage == stage)
        #expect(snapshot.isActionableToday == (stage <= .dueToday))
    }

    @Test("A chore that waits stays one chore, and its due date says since when")
    func waiting() {
        let snapshot = freshness(of: chore(every: 7, lastDone: "2026-12-01 09:00"), at: "2026-12-24 12:00")
        #expect(snapshot.isActionableToday)
        #expect(snapshot.batteryFill == 0)
        #expect(snapshot.rawFreshnessRatio < -1)
        #expect(snapshot.dueDate == TestTime.date("2026-12-08 09:00"))
    }

    @Test("A new chore is due right away")
    func neverDone() {
        let snapshot = freshness(of: chore(every: 7, lastDone: nil), at: "2026-12-24 12:00")
        #expect(snapshot.stage == .dueToday)
        #expect(snapshot.isActionableToday)
        #expect(snapshot.dueDate == TestTime.noon)
    }

    @Test("A daily chore done late at night is due again the next morning")
    func dailyDoneAtNight() {
        let chore = chore(every: 1, lastDone: "2026-12-23 23:45")
        #expect(freshness(of: chore, at: "2026-12-24 07:00").isActionableToday)
    }

    @Test("A daily chore done right after midnight stays fresh for the rest of the day")
    func dailyDoneAfterMidnight() {
        let chore = chore(every: 1, lastDone: "2026-12-24 00:10")
        let evening = freshness(of: chore, at: "2026-12-24 23:00")
        #expect(evening.stage == .fresh)
        #expect(evening.batteryFill > 0.9)
        #expect(freshness(of: chore, at: "2026-12-25 07:00").isActionableToday)
    }

    @Test("Skipping a chore restarts its interval without counting as done")
    func skipped() {
        let chore = chore(every: 7, lastDone: "2026-12-01 09:00")
        chore.freshnessAnchorDate = TestTime.noon
        let snapshot = freshness(of: chore, at: "2026-12-24 12:00")
        #expect(snapshot.stage == .fresh)
        #expect(snapshot.dueDate == TestTime.date("2026-12-31 12:00"))
    }

    @Test("A postponed chore isn't due until its new day")
    func postponed() {
        let chore = chore(every: 7, lastDone: "2026-12-01 09:00")
        chore.deferredUntilDate = TestTime.date("2026-12-25 08:30")
        let today = freshness(of: chore, at: "2026-12-24 12:00")
        #expect(!today.isActionableToday)
        #expect(today.isDeferredPastToday)
        #expect(today.stage == .warming)
        #expect(today.dueDate == TestTime.date("2026-12-25 08:30"))
        #expect(freshness(of: chore, at: "2026-12-25 09:00").isActionableToday)
    }

    @Test("A paused chore isn't due until the pause ends, even on the same day")
    func paused() {
        let chore = chore(every: 7, lastDone: "2026-12-01 09:00")
        chore.pausedUntil = TestTime.date("2026-12-24 14:00")
        let snapshot = freshness(of: chore, at: "2026-12-24 12:00")
        #expect(!snapshot.isActionableToday)
        #expect(snapshot.dueDate == TestTime.date("2026-12-24 14:00"))
        #expect(freshness(of: chore, at: "2026-12-24 14:00").isActionableToday)
    }
}
