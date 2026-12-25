import Foundation
import SwiftData
import Testing
@testable import ADHOUSEDCore

@Suite("Deleting chores and removing people")
@MainActor
struct RemovingTests {
    private let phone: TestPhone
    private let alex: UUID
    private let sam: UUID
    private let noon = TestTime.noon

    init() throws {
        phone = try .alone(with: ["Dishes", "Laundry", "Vacuum"])
        let people = try phone.people.map(\.id)
        (alex, sam) = (people[0], people[1])
    }

    private func id(of title: String) throws -> UUID {
        try phone.find(title).id
    }

    private func remove(_ person: UUID, at time: Date = TestTime.noon) throws {
        try phone.act(at: time) { context, now in
            try TaskActionService.removePerson(
                memberID: person,
                in: context,
                preferences: phone.preferences,
                now: now
            )
        }
    }

    // MARK: Chores

    @Test("A deleted chore takes its history along, and nothing else")
    func deleting() throws {
        try phone.finish("Dishes", by: alex)
        try phone.finish("Laundry", by: sam)
        let dishes = try id(of: "Dishes")
        try phone.act { context, now in
            try TaskActionService.snoozeTask(taskID: dishes, preset: .tomorrowMorning, in: context, now: now)
            try TaskActionService.snoozeTask(taskID: id(of: "Vacuum"), preset: .tomorrowMorning, in: context, now: now)
        }

        try phone.delete("Dishes")
        #expect(try phone.titles == ["Laundry", "Vacuum"])
        #expect(try phone.completions.map(\.taskID) == [id(of: "Laundry")])
        let postponements = try phone.context.fetch(FetchDescriptor<DeferralEvent>())
        #expect(try postponements.map(\.taskID) == [id(of: "Vacuum")])
        #expect(phone.removalLog.entries.map(\.id) == [dishes])
        #expect(phone.removalLog.entries.map(\.subject) == [.chore])
    }

    @Test("Deleting several at once skips the ones that are gone")
    func severalAtOnce() throws {
        let ids = try [id(of: "Dishes"), id(of: "Vacuum")]
        try phone.delete("Vacuum")
        try phone.act { try TaskActionService.deleteChores(taskIDs: ids + ids, in: $0, now: $1) }
        #expect(try phone.titles == ["Laundry"])
        #expect(Set(phone.removalLog.entries.map(\.id)) == Set(ids))

        let entries = phone.removalLog.entries
        try phone.act(at: noon.addingTimeInterval(60)) { try TaskActionService.deleteChores(taskIDs: ids, in: $0, now: $1) }
        #expect(phone.removalLog.entries == entries)
    }

    @Test("Deleting counts as later than the last edit, even one from an iPhone whose clock runs ahead")
    func clockAhead() throws {
        let nextHour = noon.addingTimeInterval(.hours(1))
        try phone.edit("Dishes", at: nextHour) { $0.title = "Dishes and pans" }
        try phone.delete("Dishes and pans")
        let date = try #require(phone.removalLog.entries.first?.date)
        #expect(date > nextHour)
    }

    // MARK: People

    @Test("Someone's chores go to the others when they're removed, and what they did stays")
    func removing() throws {
        try phone.edit("Dishes") { chore in
            chore.assignmentMode = .assigned
            chore.assignedMemberIDs = [sam]
        }
        try phone.edit("Laundry") { chore in
            chore.assignmentMode = .alternating
            chore.assignedMemberIDs = [alex, sam]
            chore.currentTurnIndex = 1
        }
        try phone.edit("Vacuum") { chore in
            chore.claimedByMemberID = sam
            chore.claimedExpiresAt = noon.addingTimeInterval(.days(2))
        }
        try phone.finish("Dishes", by: sam)

        try remove(sam, at: noon.addingTimeInterval(.hours(1)))
        #expect(try phone.people.map(\.displayName) == ["Alex"])
        let (dishes, laundry) = (try phone.find("Dishes"), try phone.find("Laundry"))
        #expect(dishes.assignmentMode == .anyone)
        #expect(dishes.assignedMemberIDs.isEmpty)
        #expect(laundry.assignmentMode == .assigned)
        #expect(laundry.responsibleMemberID == alex)
        #expect(try phone.find("Vacuum").claimedByMemberID == nil)
        #expect(try phone.completions.map(\.completedByMemberID) == [sam])
        #expect(phone.removalLog.entries.map(\.id) == [sam])
        // The chores changed, so the other iPhones have to hear about them.
        #expect(try phone.chores.allSatisfy { $0.updatedAt == noon.addingTimeInterval(.hours(1)) })
    }

    @Test("The last person can't be removed")
    func lastPerson() throws {
        try remove(sam)
        #expect(throws: PersonRemovalError.onlyPersonLeft) { try remove(alex) }
        #expect(try phone.people.map(\.id) == [alex])
        #expect(phone.removalLog.entries.map(\.id) == [sam])
    }

    @Test("When the person using this iPhone is removed, someone else is chosen")
    func thisPerson() throws {
        phone.preferences.activeMemberID = alex
        try remove(alex)
        #expect(phone.preferences.activeMemberID == sam)
    }

    @Test("Removing someone who's gone already does nothing")
    func goneAlready() throws {
        try remove(UUID())
        #expect(try phone.people.count == 2)
        #expect(phone.removalLog.entries.isEmpty)
    }
}
