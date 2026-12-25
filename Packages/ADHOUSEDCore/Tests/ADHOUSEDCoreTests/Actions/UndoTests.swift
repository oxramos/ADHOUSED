import Foundation
import SwiftData
import Testing
@testable import ADHOUSEDCore

@Suite("Taking back a finished chore")
@MainActor
struct UndoTests {
    private let phone: TestPhone
    private let dishes: ChoreTask
    private let alex: UUID
    private let sam: UUID
    private let monday = TestTime.date("2026-12-14 12:00")
    private let wednesday = TestTime.date("2026-12-16 12:00")
    private let friday = TestTime.date("2026-12-18 12:00")

    init() throws {
        phone = try .alone(with: ["Dishes"])
        dishes = try phone.find("Dishes")
        let people = try phone.people.map(\.id)
        (alex, sam) = (people[0], people[1])
    }

    @discardableResult
    private func takeBack(_ completion: CompletionRecord?, at time: Date = TestTime.noon) throws -> Bool {
        try phone.act(at: time) { context, now in
            try TaskActionService.undoLastCompletion(
                taskID: dishes.id,
                explicitCompletionID: completion?.id,
                in: context,
                now: now
            )
        }
    }

    @Test("Without saying which, the latest goes")
    func latest() throws {
        try phone.finish("Dishes", by: alex, at: monday)
        try phone.finish("Dishes", by: sam, at: wednesday)
        #expect(try takeBack(nil))
        #expect(dishes.lastCompletedAt == monday)
        #expect(dishes.lastCompletedByMemberID == alex)
        #expect(dishes.totalCompletionsCount == 1)
        #expect(try phone.completions.map(\.completedAt) == [monday])
    }

    @Test("A chore that was done again since stays done when an older one goes")
    func older() throws {
        let first = try phone.finish("Dishes", by: alex, at: monday)
        let second = try phone.finish("Dishes", by: sam, at: wednesday)
        #expect(try takeBack(first))
        #expect(dishes.lastCompletedAt == wednesday)
        #expect(dishes.lastCompletedByMemberID == sam)
        #expect(dishes.totalCompletionsCount == 1)

        // The one that's gone doesn't come back when the later one goes too.
        #expect(try takeBack(second))
        #expect(dishes.lastCompletedAt == nil)
        #expect(dishes.lastCompletedByMemberID == nil)
        #expect(dishes.totalCompletionsCount == 0)
    }

    @Test("Three times done, and the middle one goes")
    func middle() throws {
        try phone.finish("Dishes", by: alex, at: monday)
        let second = try phone.finish("Dishes", by: sam, at: wednesday)
        try phone.finish("Dishes", by: alex, at: friday)
        try takeBack(second)
        #expect(dishes.lastCompletedAt == friday)
        try takeBack(nil)
        #expect(dishes.lastCompletedAt == monday)
        #expect(dishes.lastCompletedByMemberID == alex)
    }

    @Test("What was put off before an older completion comes back only when nothing is left of either")
    func postponementBeforeAnOlderOne() throws {
        let tomorrow = monday.addingTimeInterval(.days(1))
        try phone.edit("Dishes", at: monday.addingTimeInterval(-60)) { chore in
            chore.deferredUntilDate = tomorrow
            chore.deferralCount = 2
        }
        let first = try phone.finish("Dishes", by: alex, at: monday)
        let second = try phone.finish("Dishes", by: alex, at: wednesday)
        try takeBack(first)
        #expect(dishes.deferredUntilDate == nil)
        #expect(dishes.deferralCount == 0)
        try takeBack(second)
        #expect(dishes.deferredUntilDate == tomorrow)
        #expect(dishes.deferralCount == 2)
    }

    @Test("A date someone set by hand stays")
    func dateSetByHand() throws {
        let completion = try phone.finish("Dishes", by: alex, at: wednesday)
        try phone.edit("Dishes", at: friday) { $0.lastCompletedAt = monday }
        try takeBack(completion)
        #expect(dishes.lastCompletedAt == monday)
        #expect(try phone.completions.isEmpty)
    }

    @Test("Taking back a finish leaves what was partly done later")
    func partlyDoneLater() throws {
        let finish = try phone.finish("Dishes", by: alex, at: monday)
        let some = try phone.act(at: wednesday) { context, now in
            try TaskActionService.completeTaskPartially(
                taskID: dishes.id,
                byMemberID: sam,
                in: context,
                now: now,
                calendar: TestTime.london
            )
        }
        let anchor = dishes.freshnessAnchorDate
        #expect(anchor != nil)

        try takeBack(finish)
        #expect(dishes.lastCompletedAt == nil)
        #expect(dishes.freshnessAnchorDate == anchor)
        #expect(dishes.totalCompletionsCount == 1)

        try takeBack(some)
        #expect(dishes.freshnessAnchorDate == nil)
        #expect(dishes.totalCompletionsCount == 0)
    }

    // MARK: Turns

    @Test("The turn goes back too")
    func turn() throws {
        try phone.edit("Dishes", at: monday) { chore in
            chore.assignmentMode = .alternating
            chore.assignedMemberIDs = [alex, sam]
        }
        let first = try phone.finish("Dishes", by: alex, at: wednesday)
        #expect(dishes.responsibleMemberID == sam)
        try takeBack(first)
        #expect(dishes.responsibleMemberID == alex)
    }

    @Test("When an older completion goes, turns are as if it had never happened")
    func turnsWithoutAnOlderOne() throws {
        try phone.edit("Dishes", at: monday.addingTimeInterval(-60)) { chore in
            chore.assignmentMode = .alternating
            chore.assignedMemberIDs = [alex, sam]
        }
        // Alex checked it off by accident, and then really did it.
        let slip = try phone.finish("Dishes", by: alex, at: monday)
        try phone.finish("Dishes", by: alex, at: wednesday)
        try takeBack(slip)
        #expect(dishes.responsibleMemberID == sam)
        try takeBack(nil)
        #expect(dishes.responsibleMemberID == alex)
    }

    // MARK: Putting it back after all

    private func state(of chore: ChoreTask) -> [String: SyncValue] {
        ChoreTask.syncFields.values(of: chore)
    }

    private func remove(_ completion: CompletionRecord?) throws -> TaskActionService.RemovedCompletion {
        let id = try #require(completion?.id)
        let removed = try phone.act { try TaskActionService.removeCompletion(id, in: $0, now: $1) }
        return try #require(removed)
    }

    @Test("Everything is as it was after changing one's mind twice", arguments: [0, 1, 2])
    func puttingBack(position: Int) throws {
        try phone.edit("Dishes", at: monday.addingTimeInterval(-60)) { chore in
            chore.assignmentMode = .alternating
            chore.assignedMemberIDs = [alex, sam]
            chore.deferralCount = 2
        }
        for (person, day) in [(alex, monday), (sam, wednesday), (alex, friday)] {
            try phone.finish("Dishes", by: person, at: day)
        }
        let before = state(of: dishes)
        let history = try phone.completions.map { CompletionRecord.syncFields.values(of: $0) }

        let removed = try remove(phone.completions[position])
        #expect(try phone.completions.count == 2)
        #expect(state(of: dishes) != before)
        try phone.act { try TaskActionService.putBack(removed, in: $0, now: $1) }
        #expect(state(of: dishes) == before)
        #expect(try phone.completions.map { CompletionRecord.syncFields.values(of: $0) } == history)
    }

    @Test("What was changed in the meantime stays, and the other iPhone takes it for a new one")
    func puttingBackAfterAnEdit() throws {
        let completion = try phone.finish("Dishes", by: alex, at: monday)
        let oldID = completion?.id
        let removed = try remove(completion)
        try phone.edit("Dishes") { $0.title = "Wash up" }
        try phone.act { try TaskActionService.putBack(removed, in: $0, now: $1) }
        #expect(dishes.title == "Wash up")
        #expect(dishes.lastCompletedAt == monday)
        #expect(dishes.totalCompletionsCount == 1)
        #expect(try phone.completions.first?.id != oldID)
        #expect(phone.removalLog.entries.map(\.id) == [oldID])
    }

    @Test("A win whose chore was deleted by an earlier version can go too")
    func withoutChore() throws {
        let win = CompletionRecord(taskID: UUID(), householdID: UUID(), completedAt: monday)
        phone.context.insert(win)
        try phone.context.save()
        let removed = try remove(win)
        #expect(try phone.completions.isEmpty)
        try phone.act { try TaskActionService.putBack(removed, in: $0, now: $1) }
        #expect(try phone.completions.map(\.completedAt) == [monday])
    }

    // MARK: Nothing to take back

    @Test("There may be nothing to take back")
    func nothing() throws {
        let lastEdit = dishes.updatedAt
        #expect(try !takeBack(nil))
        #expect(dishes.updatedAt == lastEdit)
    }

    @Test("A completion that's gone already isn't replaced by another one")
    func alreadyGone() throws {
        let first = try phone.finish("Dishes", by: alex, at: monday)
        let second = try phone.finish("Dishes", by: alex, at: wednesday)
        let gone = try #require(second?.id)
        try takeBack(second)
        let again = try phone.act { context, now in
            try TaskActionService.undoLastCompletion(
                taskID: dishes.id,
                explicitCompletionID: gone,
                in: context,
                now: now
            )
        }
        #expect(!again)
        #expect(try phone.completions.map(\.id) == [first?.id])
        #expect(dishes.lastCompletedAt == monday)
    }

    @Test("Everything taken back is noted for the other iPhone")
    func noted() throws {
        let completion = try phone.finish("Dishes", by: alex, at: monday)
        let id = try #require(completion?.id)
        try takeBack(completion)
        #expect(phone.removalLog.entries == [
            RemovalLog.Entry(id: id, subject: .completion, date: TestTime.noon)
        ])
    }
}
