import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Taking turns")
@MainActor
struct TakingTurnsTests {
    private let phone: TestPhone
    private let dishes: ChoreTask
    private let alex: UUID
    private let sam: UUID
    private let kim: UUID

    init() throws {
        phone = try .alone(with: ["Dishes"], people: ["Alex", "Sam", "Kim"])
        dishes = try phone.find("Dishes")
        let people = try phone.people.map(\.id)
        (alex, sam, kim) = (people[0], people[1], people[2])
        try takeTurns(people)
    }

    private func takeTurns(_ people: [UUID]) throws {
        try phone.edit("Dishes", at: TestTime.noon.addingTimeInterval(-.days(1))) { chore in
            chore.assignmentMode = .alternating
            chore.assignedMemberIDs = people
            chore.currentTurnIndex = 0
        }
    }

    /// Someone finishes the chore, and then it's the turn of the person this returns.
    private func next(after person: UUID, hour: Double) throws -> UUID? {
        try phone.finish("Dishes", by: person, at: TestTime.noon.addingTimeInterval(.hours(hour)))
        return dishes.responsibleMemberID
    }

    @Test("Three people go in order")
    func inOrder() throws {
        #expect(dishes.responsibleMemberID == alex)
        #expect(dishes.isActionable(forMemberID: alex))
        #expect(!dishes.isActionable(forMemberID: sam))
        #expect(try next(after: alex, hour: 0) == sam)
        #expect(try next(after: sam, hour: 1) == kim)
        #expect(try next(after: kim, hour: 2) == alex)
    }

    @Test("Someone who did it out of turn isn't next")
    func outOfTurn() throws {
        #expect(try next(after: sam, hour: 0) == kim)
        try takeTurns([alex, sam])
        // With two people it's still the turn of the one who didn't do it.
        #expect(try next(after: sam, hour: 1) == alex)
    }

    @Test("Doing some of it keeps the turn")
    func partly() throws {
        try phone.act { context, now in
            try TaskActionService.completeTaskPartially(taskID: dishes.id, byMemberID: alex, in: context, now: now)
        }
        #expect(dishes.responsibleMemberID == alex)
    }

    @Test("Someone who doesn't live here anymore doesn't get a turn")
    func someoneMovedOut() throws {
        // Version 1 left people who were removed in the list.
        try takeTurns([alex, UUID(), kim])
        #expect(try next(after: alex, hour: 0) == kim)
        #expect(dishes.assignedMemberIDs == [alex, kim])
    }

    @Test("If it's the turn of someone who left, the next person takes over")
    func theirTurn() throws {
        try takeTurns([UUID(), sam, kim])
        let lastEdit = dishes.updatedAt
        #expect(try phone.clearExpired() == 1)
        #expect(dishes.assignedMemberIDs == [sam, kim])
        #expect(dishes.responsibleMemberID == sam)
        #expect(dishes.updatedAt == lastEdit)
    }

    @Test("When only one person is left, the chore is theirs, and when nobody is, it's anyone's")
    func fewLeft() throws {
        try takeTurns([alex, UUID()])
        try phone.clearExpired()
        #expect(dishes.assignmentMode == .assigned)
        #expect(dishes.responsibleMemberID == alex)

        try phone.edit("Dishes") { $0.assignedMemberIDs = [UUID()] }
        try phone.clearExpired()
        #expect(dishes.assignmentMode == .anyone)
        #expect(dishes.assignedMemberIDs.isEmpty)
        #expect(dishes.isActionable(forMemberID: sam))
    }

    @Test("A chore that's always the same person's stays theirs when someone else does it")
    func alwaysTheSamePerson() throws {
        try phone.edit("Dishes") { chore in
            chore.assignmentMode = .assigned
            chore.assignedMemberIDs = [kim]
        }
        #expect(try next(after: alex, hour: 1) == kim)
    }
}
