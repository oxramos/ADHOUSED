import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Chores for whenever someone can")
@MainActor
struct WheneverTests {
    private let calendar = TestTime.london

    private func baseboards(lastDone: String?) -> ChoreTask {
        ChoreTask(
            householdID: UUID(),
            title: "Wipe baseboards",
            scheduleMode: .flexibleWhenAble,
            intervalCount: 7,
            lastCompletedAt: lastDone.map { TestTime.date($0) }
        )
    }

    private func freshness(of chore: ChoreTask, at time: String) -> TaskFreshnessSnapshot {
        FreshnessCalculator.snapshot(for: chore, now: TestTime.date(time), calendar: calendar)
    }

    @Test("However long ago it was done, it's open but never due", arguments: ["2026-12-01 10:00", nil])
    func neverDue(lastDone: String?) {
        let snapshot = freshness(of: baseboards(lastDone: lastDone), at: "2026-12-24 12:00")
        #expect(snapshot.isOpenFlexiblePickup)
        #expect(!snapshot.isActionableToday)
        #expect(snapshot.stage == .warming)
    }

    @Test("Once done it closes, and opens again a little before its interval is over")
    func opensAgain() {
        let chore = baseboards(lastDone: "2026-12-14 12:00")
        let sameDay = freshness(of: chore, at: "2026-12-14 20:00")
        #expect(sameDay.batteryFill == 1)
        #expect(sameDay.dueDate == TestTime.date("2026-12-21 12:00"))

        let friday = freshness(of: chore, at: "2026-12-18 12:00")
        #expect(!friday.isOpenFlexiblePickup)
        #expect(friday.stage == .fresh)
        #expect(friday.batteryFill < 1)
        #expect(freshness(of: chore, at: "2026-12-20 12:00").isOpenFlexiblePickup)
    }

    @Test("Postponed to tomorrow, it isn't open today")
    func postponed() {
        let chore = baseboards(lastDone: nil)
        chore.deferredUntilDate = TestTime.date("2026-12-25 08:30")
        let snapshot = freshness(of: chore, at: "2026-12-24 12:00")
        #expect(!snapshot.isOpenFlexiblePickup)
        #expect(snapshot.isDeferredPastToday)
        #expect(freshness(of: chore, at: "2026-12-25 09:00").isOpenFlexiblePickup)
    }
}
