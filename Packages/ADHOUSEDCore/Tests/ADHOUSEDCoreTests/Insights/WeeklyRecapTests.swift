import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("The last seven days")
@MainActor
struct WeeklyRecapTests {
    private let now = TestTime.noon

    private func chore(_ title: String, in room: RoomCategory, lastDone daysAgo: Double, minutes: Int = 5) -> ChoreTask {
        ChoreTask(
            householdID: UUID(),
            title: title,
            room: room,
            intervalCount: 7,
            lastCompletedAt: now.addingTimeInterval(-.days(daysAgo)),
            estimatedMinutes: minutes
        )
    }

    private func win(_ chore: ChoreTask, daysAgo: Double, seconds: Int? = nil, isPartial: Bool = false) -> CompletionRecord {
        CompletionRecord(
            taskID: chore.id,
            householdID: chore.householdID,
            completedAt: now.addingTimeInterval(-.days(daysAgo)),
            sprintSecondsElapsed: seconds,
            isPartial: isPartial
        )
    }

    @Test("They count wins, chores done in part, and the time all of it took")
    func totals() {
        let vacuum = chore("Vacuum the rugs", in: .living, lastDone: 1, minutes: 12)
        let shower = chore("Scrub the shower", in: .bathroom, lastDone: 8)
        let recap = InsightsEngine.weeklyWins(
            tasks: [vacuum, shower],
            completions: [
                win(vacuum, daysAgo: 0, seconds: 180, isPartial: true),
                win(vacuum, daysAgo: 1),
                win(shower, daysAgo: 6.4, seconds: 600),
                win(shower, daysAgo: 7, seconds: 600)
            ],
            now: now,
            calendar: TestTime.london
        )
        #expect(recap.totalWinsThisWeek == 3)
        #expect(recap.partialWinsThisWeek == 1)
        // 3 minutes on the timer, 12 estimated and 10 on the timer.
        #expect(recap.totalFocusMinutesThisWeek == 25)
        #expect(recap.freshestRoom == .living)
    }

    @Test("Someone who said no to a slower rhythm isn't asked again for a while")
    func dismissedSuggestion() {
        let vacuum = chore("Vacuum the rugs", in: .living, lastDone: 1)
        let wins = [36, 24, 12, 1].map { win(vacuum, daysAgo: $0) }
        func suggestion() -> AdaptiveCadenceSuggestion? {
            InsightsEngine.adaptiveCadence(for: vacuum, completions: wins, deferrals: [], now: now)
        }
        #expect(suggestion()?.suggestedIntervalDays == 12)
        vacuum.cadenceSuggestionDismissedUntil = now.addingTimeInterval(.days(30))
        #expect(suggestion() == nil)
        vacuum.cadenceSuggestionDismissedUntil = now
        #expect(suggestion() != nil)
    }
}
