import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Fresh start")
@MainActor
struct FreshStartTests {
    private let phone: TestPhone
    private let noon = TestTime.noon
    private let calendar = TestTime.london
    private let pile = (1...6).map { "Chore \($0)" }

    /// Medicine with an alarm, and six chores that have been waiting for almost two weeks.
    init() throws {
        phone = try .alone(with: ["Pet medicine"] + (1...6).map { "Chore \($0)" })
        for title in pile {
            try phone.edit(title, at: noon.addingTimeInterval(-.days(1))) { chore in
                chore.lastCompletedAt = noon.addingTimeInterval(-.days(20))
                chore.deferralCount = 2
            }
        }
        try phone.edit("Pet medicine", at: noon.addingTimeInterval(-.days(1))) { chore in
            chore.intervalCount = 1
            chore.lastCompletedAt = noon.addingTimeInterval(-.days(3))
            chore.intensityTier = .cutoffSystemAlarm
        }
    }

    private func due(at time: Date = TestTime.noon) throws -> [String] {
        try phone.chores
            .filter { FreshnessCalculator.snapshot(for: $0, now: time, calendar: calendar).isActionableToday }
            .map(\.title)
    }

    @discardableResult
    private func start(perDay: Int = 2, keepsAlarms: Bool = true) throws -> TaskActionService.FreshStartResult {
        try phone.act { context, now in
            try TaskActionService.performFreshStart(
                maxPerDay: perDay,
                keepAlarmTierToday: keepsAlarms,
                in: context,
                preferences: phone.preferences,
                now: now,
                calendar: calendar
            )
        }
    }

    @Test("Two chores stay today, the one with an alarm among them, and the others get two a day")
    func spreads() throws {
        #expect(try due().count == 7)
        let result = try start()
        #expect(result.spreadTaskCount == 5)
        #expect(result.items.count == 5)

        let today = try due()
        #expect(today.count == 2)
        #expect(today.contains("Pet medicine"))
        // They come back at the start of the day, two at a time.
        let returns = try phone.chores.compactMap(\.deferredUntilDate).sorted()
        #expect(returns == ["2026-12-25", "2026-12-25", "2026-12-26", "2026-12-26", "2026-12-27"].map {
            TestTime.date("\($0) 08:30")
        })
        #expect(try due(at: TestTime.date("2026-12-25 08:30")).count == 4)
        #expect(try due(at: TestTime.date("2026-12-27 08:30")).count == 7)
    }

    @Test("Chores with an alarm stay even when that's more than the usual number")
    func alarmsStay() throws {
        for title in pile.prefix(3) {
            try phone.edit(title) { $0.intensityTier = .cutoffSystemAlarm }
        }
        try start()
        #expect(try due() == ["Chore 1", "Chore 2", "Chore 3", "Pet medicine"])
    }

    @Test("What someone else has to do stays where it is")
    func onlyOnesOwn() throws {
        let people = try phone.people.map(\.id)
        phone.preferences.activeMemberID = people[1]
        for (index, title) in pile.enumerated() {
            try phone.edit(title) { chore in
                chore.assignmentMode = .assigned
                chore.assignedMemberIDs = [people[index % 2]]
            }
        }
        // The medicine and one of Sam's stay, and only Sam's other two are given another day.
        #expect(try start().spreadTaskCount == 2)
        #expect(try phone.chores.filter { $0.deferredUntilDate != nil }.map(\.responsibleMemberID) == [people[1], people[1]])
    }

    @Test("Chores on set days get a day of their own as well")
    func setDays() throws {
        for title in pile {
            try phone.edit(title) { chore in
                chore.scheduleMode = .fixedCalendar
                chore.fixedWeekdays = Array(1...7)
            }
        }
        try start(perDay: 1)
        #expect(try due() == ["Pet medicine"])
        #expect(try due(at: TestTime.date("2026-12-25 08:30")).count == 2)
    }

    @Test("Taking it back puts every chore where it was")
    func reverts() throws {
        let result = try start()
        #expect(try phone.chores.contains { $0.deferralCount == 0 && $0.deferredUntilDate != nil })
        try phone.act(at: noon.addingTimeInterval(5)) { try TaskActionService.revertFreshStart(result, in: $0, now: $1) }
        #expect(try due().count == 7)
        for title in pile {
            let chore = try phone.find(title)
            #expect(chore.deferralCount == 2)
            #expect(chore.deferredUntilDate == nil)
            #expect(chore.freshnessAnchorDate == nil)
        }
    }

    @Test("A chore deleted since doesn't get in the way of taking it back")
    func revertsWithoutDeleted() throws {
        let result = try start()
        let moved = try #require(result.items.first?.taskID)
        let title = try #require(try phone.chores.first { $0.id == moved }?.title)
        try phone.delete(title)
        try phone.act(at: noon.addingTimeInterval(5)) { try TaskActionService.revertFreshStart(result, in: $0, now: $1) }
        #expect(try due().count == 6)
    }

    @Test("Without a pile nothing moves")
    func nothingToSpread() throws {
        for title in pile { try phone.finish(title, at: noon.addingTimeInterval(-.hours(1))) }
        let edits = try phone.chores.map(\.updatedAt)
        #expect(try start().spreadTaskCount == 0)
        #expect(try phone.chores.map(\.updatedAt) == edits)
        #expect(try due() == ["Pet medicine"])
    }
}
