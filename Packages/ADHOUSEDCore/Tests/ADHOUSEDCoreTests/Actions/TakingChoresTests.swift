import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Taking a chore that's open to anyone")
@MainActor
struct TakingChoresTests {
    private let phone: TestPhone
    private let baseboards: ChoreTask
    private let alex: UUID
    private let sam: UUID
    private let noon = TestTime.noon

    init() throws {
        phone = try .alone(with: ["Baseboards"])
        baseboards = try phone.find("Baseboards")
        let people = try phone.people.map(\.id)
        (alex, sam) = (people[0], people[1])
        try phone.edit("Baseboards", at: noon.addingTimeInterval(-.days(1))) { $0.scheduleMode = .flexibleWhenAble }
    }

    @discardableResult
    private func toggle(_ person: UUID?, at time: Date = TestTime.noon) throws -> Bool {
        try phone.act(at: time) { context, now in
            try TaskActionService.toggleTaskClaim(
                taskID: baseboards.id,
                byMemberID: person,
                in: context,
                now: now,
                calendar: TestTime.london
            )
        }
    }

    @Test("It's theirs until the end of the week")
    func untilTheEndOfTheWeek() throws {
        #expect(try toggle(alex))
        #expect(baseboards.isClaimed(by: alex, at: noon))
        #expect(baseboards.responsibleMemberID(at: noon) == alex)
        #expect(baseboards.isActionable(forMemberID: alex, at: noon))
        #expect(!baseboards.isActionable(forMemberID: sam, at: noon))

        #expect(baseboards.claimedExpiresAt == TestTime.date("2026-12-27"))
        let sunday = TestTime.date("2026-12-27 09:00")
        #expect(baseboards.activeClaimedByMemberID(at: sunday) == nil)
        #expect(baseboards.isActionable(forMemberID: sam, at: sunday))
    }

    @Test("A chore with a longer interval is theirs until it would be due")
    func longerInterval() throws {
        try phone.edit("Baseboards") { chore in
            chore.intervalCount = 30
            chore.lastCompletedAt = noon.addingTimeInterval(-.days(10))
        }
        try toggle(alex)
        #expect(baseboards.claimedExpiresAt == noon.addingTimeInterval(.days(20)))
    }

    @Test("Tapping again opens it to anyone, and someone else can take it over")
    func toggles() throws {
        try toggle(alex)
        try toggle(alex)
        #expect(baseboards.claimedByMemberID == nil)
        #expect(baseboards.claimedExpiresAt == nil)

        try toggle(alex)
        try toggle(sam)
        #expect(baseboards.isClaimed(by: sam, at: noon))
    }

    @Test("Someone unknown stands for the person at hand")
    func unknownPerson() throws {
        try toggle(UUID())
        #expect(baseboards.claimedByMemberID == alex)
    }

    @Test("What someone took but didn't get to is opened again, which isn't an edit")
    func ranOut() throws {
        try toggle(alex)
        let lastEdit = baseboards.updatedAt
        #expect(try phone.clearExpired(at: noon.addingTimeInterval(.days(2))) == 0)
        #expect(baseboards.claimedByMemberID == alex)
        #expect(try phone.clearExpired(at: noon.addingTimeInterval(.days(3))) == 1)
        #expect(baseboards.claimedByMemberID == nil)
        #expect(baseboards.updatedAt == lastEdit)
    }

    @Test("Finishing it settles that, and undoing brings it back")
    func finishing() throws {
        try toggle(alex)
        try phone.finish("Baseboards", by: alex, at: noon.addingTimeInterval(.hours(1)))
        #expect(baseboards.claimedByMemberID == nil)
        try phone.takeBack("Baseboards", at: noon.addingTimeInterval(.hours(2)))
        #expect(baseboards.isClaimed(by: alex, at: noon.addingTimeInterval(.hours(2))))
    }

    @Test("A chore that's gone can't be taken")
    func missingChore() throws {
        let isTaken = try phone.act { context, now in
            try TaskActionService.claimTaskForTaking(taskID: UUID(), byMemberID: alex, in: context, now: now)
        }
        #expect(!isTaken)
    }
}
