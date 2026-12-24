import Foundation
import SwiftData
import Testing
@testable import ADHOUSEDCore

@MainActor
@Suite("Sync: two iPhones, one home")
struct SharedHomeTests {
    private let cloud = FakeCloud()

    private func time(_ minutes: Double) -> Date {
        TestTime.noon.addingTimeInterval(minutes * 60)
    }

    // MARK: Joining

    @Test("The first sync puts the whole home into iCloud")
    func firstSync() async throws {
        let phone = try TestPhone(ownsHome: true)
        try phone.setUp(chores: ["Dishes", "Vacuum"])
        try await phone.sync(with: cloud)

        #expect(cloud.names(of: .home) == [CloudKind.homeName])
        #expect(cloud.names(of: .person).count == 2)
        #expect(cloud.names(of: .chore).count == 2)
        #expect(cloud[CloudKind.homeName]?.values["name"] == .text("Our place"))
        #expect(phone.timesToldAboutChanges == 0)

        cloud.failure = { request in
            if case .save = request { return .failed(code: 1) }
            return nil
        }
        try await phone.sync(with: cloud)
    }

    @Test("Joining brings everything over, and nothing goes back that didn't change")
    func joining() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Dishes", "Vacuum"], in: cloud)

        #expect(try second.home?.name == "Our place")
        #expect(try second.home?.id == first.home?.id)
        #expect(try second.people.map(\.displayName) == ["Alex", "Sam"])
        #expect(try second.titles == ["Dishes", "Vacuum"])
        #expect(second.preferences.hasCompletedOnboarding)
        #expect(second.timesToldAboutChanges == 1)
        #expect(cloud.savedNames.count == 5)
    }

    @Test("Someone who joins with a home of their own keeps their chores and takes over the other home's name and hours")
    func joiningWithOwnHome() async throws {
        let first = try TestPhone(ownsHome: true)
        try first.setUp(chores: ["Dishes"])
        try first.home?.awakeStartMinutes = 420
        try await first.sync(with: cloud)

        let second = try TestPhone(ownsHome: false)
        try second.setUp(chores: ["Water plants"], people: ["Sam"])
        try second.home?.name = "Sam's flat"
        try second.home?.updatedAt = time(500)
        try second.join()
        try await second.sync(with: cloud)
        try await first.sync(with: cloud)

        for phone in [first, second] {
            #expect(try phone.home?.name == "Our place")
            #expect(try phone.home?.awakeStartMinutes == 420)
            #expect(try phone.titles == ["Dishes", "Water plants"])
            #expect(try phone.people.count == 3)
        }
    }

    @Test("A home that isn't in iCloud anymore isn't recreated by someone who joined it")
    func joiningNothing() async throws {
        let phone = try TestPhone(ownsHome: false)
        try phone.setUp(chores: ["Water plants"])
        try phone.join()
        await #expect(throws: CloudSyncError.homeGone) { try await phone.sync(with: cloud) }
        #expect(cloud.names.isEmpty)
        #expect(try phone.chores.count == 1)
    }

    // MARK: Editing

    @Test("Edits to the same chore on both iPhones both survive")
    func bothEdit() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Dishes"], in: cloud)
        let sam = try #require(try second.people.last).id

        try first.edit("Dishes", at: time(1)) { $0.title = "Do the dishes" }
        try second.finish("Dishes", by: sam, at: time(2))
        try await second.sync(with: cloud, at: time(3))
        try await first.sync(with: cloud, at: time(4))
        try await second.sync(with: cloud, at: time(5))

        for phone in [first, second] {
            let chore = try #require(try phone.chore("Do the dishes"))
            #expect(chore.lastCompletedByMemberID == sam)
            #expect(chore.lastCompletedAt == time(2))
            #expect(chore.totalCompletionsCount == 1)
        }
    }

    @Test("A person renamed on one iPhone keeps the new name")
    func rename() async throws {
        let (first, second) = try await TestPhone.couple(sharing: [], in: cloud)
        try first.act(at: time(1)) { context, now in
            let alex = try #require(try first.people.first)
            alex.displayName = "Alexandra"
            alex.updatedAt = now
            try context.save()
        }
        try await second.sync(with: cloud, at: time(2))
        try await first.sync(with: cloud, at: time(3))
        try await second.sync(with: cloud, at: time(4))

        #expect(try first.people.map(\.displayName) == ["Alexandra", "Sam"])
        #expect(try second.people.map(\.displayName) == ["Alexandra", "Sam"])
    }

    @Test("An iPhone whose clock is an hour behind can still change things")
    func slowClock() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Dishes"], in: cloud)
        second.clockError = -.hours(1)

        try first.act(at: time(1)) { context, now in
            let chore = try #require(try first.chore("Dishes"))
            try TaskActionService.pauseSingleTaskUntil(
                taskID: chore.id, resumeDate: time(600), in: context, now: now
            )
        }
        try await first.sync(with: cloud, at: time(1))
        try await second.sync(with: cloud, at: time(2))
        try second.act(at: time(3)) { context, now in
            let chore = try #require(try second.chore("Dishes"))
            try TaskActionService.pauseSingleTaskUntil(taskID: chore.id, resumeDate: nil, in: context, now: now)
        }
        try await second.sync(with: cloud, at: time(3))
        try await first.sync(with: cloud, at: time(4))

        #expect(try first.chore("Dishes")?.pausedUntil == nil)
    }

    @Test("Breaks and own catalog chores added on both iPhones all survive")
    func lists() async throws {
        let (first, second) = try await TestPhone.couple(sharing: [], in: cloud)
        let trip = VacationBreakWindow(title: "Trip", startDate: time(60), endDate: time(6000))
        let visit = VacationBreakWindow(title: "Visit", startDate: time(9000), endDate: time(9500))
        first.preferences.vacationBreaks = [trip]
        second.preferences.vacationBreaks = [visit]

        try await first.sync(with: cloud)
        try await second.sync(with: cloud)
        try await first.sync(with: cloud)
        #expect(first.preferences.vacationBreaks.map(\.title) == ["Trip", "Visit"])
        #expect(second.preferences.vacationBreaks.map(\.title) == ["Trip", "Visit"])

        second.preferences.vacationBreaks.removeFirst()
        try await second.sync(with: cloud)
        try await first.sync(with: cloud)
        #expect(first.preferences.vacationBreaks.map(\.title) == ["Visit"])
    }

    @Test("After a break, chores carry on once, no matter which iPhone notices first")
    func breakEnds() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Vacuum"], in: cloud)
        let done = time(-60)
        try first.finish("Vacuum", at: done)
        first.preferences.vacationBreaks = [VacationBreakWindow(title: "Trip", startDate: time(0), endDate: time(600))]
        try await first.sync(with: cloud, at: time(1))
        try await second.sync(with: cloud, at: time(2))

        try await first.sync(with: cloud, at: time(700))
        try await second.sync(with: cloud, at: time(701))
        try await first.sync(with: cloud, at: time(702))
        for phone in [first, second] {
            #expect(phone.preferences.vacationBreaks.isEmpty)
            #expect(try phone.chore("Vacuum")?.effectiveFreshnessAnchor == done.addingTimeInterval(.minutes(600)))
        }
    }

    // MARK: Deleting

    @Test("A chore deleted on either iPhone goes on both and stays away")
    func deleting() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Dishes", "Vacuum"], in: cloud)
        try first.delete("Dishes", at: time(1))
        try second.delete("Vacuum", at: time(1))
        for minute in 2...4 {
            try await first.sync(with: cloud, at: time(Double(minute)))
            try await second.sync(with: cloud, at: time(Double(minute)))
            #expect(try first.chore("Dishes") == nil)
            #expect(try second.chore("Vacuum") == nil)
        }
        #expect(try first.chores.isEmpty)
        #expect(try second.chores.isEmpty)
    }

    @Test("Version 1 sees a deleted chore as archived")
    func deletingForVersionOne() async throws {
        let (first, _) = try await TestPhone.couple(sharing: ["Dishes"], in: cloud)
        let chore = try #require(try first.chore("Dishes"))
        let name = CloudKind.chore.name(for: chore.id)
        try first.delete("Dishes", at: time(1))
        try await first.sync(with: cloud, at: time(2))

        let record = try #require(cloud[name])
        #expect(record.values["isArchived"] == .number(1))
        #expect(record.values["title"] == .text("Dishes"))
        #expect(record.values["updatedAt"] == SyncValue(time(1)))
    }

    @Test("A chore someone edits after it was deleted elsewhere comes back with its history")
    func comingBack() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Dishes"], in: cloud)
        try second.finish("Dishes", at: time(1))
        try await second.sync(with: cloud, at: time(2))
        try await first.sync(with: cloud, at: time(2))

        try first.delete("Dishes", at: time(3))
        try await first.sync(with: cloud, at: time(4))
        #expect(try first.completions.isEmpty)
        try second.edit("Dishes", at: time(5)) { $0.title = "Do the dishes" }
        try await second.sync(with: cloud, at: time(6))
        try await first.sync(with: cloud, at: time(7))
        try await first.sync(with: cloud, at: time(8))

        for phone in [first, second] {
            #expect(try phone.chore("Do the dishes")?.isArchived == false)
            #expect(try phone.completions.count == 1)
        }
    }

    @Test("Removing a person takes them out on both iPhones")
    func removingPerson() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Dishes"], in: cloud)
        let sam = try #require(try first.people.last)
        try first.edit("Dishes", at: time(1)) { chore in
            chore.assignmentMode = .assigned
            chore.assignedMemberIDs = [sam.id]
        }
        try await first.sync(with: cloud, at: time(1))
        try await second.sync(with: cloud, at: time(1))
        try first.act(at: time(2)) { context, now in
            try TaskActionService.removePerson(memberID: sam.id, in: context, now: now)
        }
        try await first.sync(with: cloud, at: time(3))
        try await second.sync(with: cloud, at: time(3))

        #expect(try second.people.map(\.displayName) == ["Alex"])
        #expect(try second.chore("Dishes")?.assignmentMode == .anyone)
        #expect(try second.chore("Dishes")?.assignedMemberIDs == [])
    }

    // MARK: History

    @Test("What each person did shows up on both iPhones, once")
    func sharedHistory() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Dishes", "Vacuum"], in: cloud)
        let people = try first.people.map(\.id)
        try first.act(at: time(1)) { context, now in
            try TaskActionService.completeTask(
                taskID: try #require(try first.chore("Dishes")).id,
                byMemberID: people[0], enableWidgetUndoWindow: false, sprintSecondsElapsed: 90, in: context, now: now
            )
        }
        try second.act(at: time(2)) { context, now in
            try TaskActionService.completeTaskPartially(
                taskID: try #require(try second.chore("Vacuum")).id, byMemberID: people[1], in: context, now: now
            )
        }
        for minute in 3...6 {
            try await first.sync(with: cloud, at: time(Double(minute)))
            try await second.sync(with: cloud, at: time(Double(minute)))
        }
        for phone in [first, second] {
            let completions = try phone.completions
            #expect(completions.map(\.completedByMemberID) == people)
            #expect(completions.map(\.isPartial) == [false, true])
            #expect(completions.first?.sprintSecondsElapsed == 90)
        }
    }

    @Test("Taking back a completion takes it back everywhere")
    func sharedUndo() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Dishes"], in: cloud)
        try first.finish("Dishes", at: time(1))
        try await first.sync(with: cloud, at: time(2))
        try await second.sync(with: cloud, at: time(2))
        #expect(try second.completions.count == 1)

        try second.takeBack("Dishes", at: time(3))
        try await second.sync(with: cloud, at: time(4))
        try await first.sync(with: cloud, at: time(4))
        try await second.sync(with: cloud, at: time(5))
        for phone in [first, second] {
            #expect(try phone.completions.isEmpty)
            #expect(try phone.chore("Dishes")?.lastCompletedAt == nil)
            #expect(try phone.chore("Dishes")?.totalCompletionsCount == 0)
        }
    }

    @Test("Completions older than 120 days stay on the iPhone that has them")
    func oldHistory() async throws {
        let first = try TestPhone(ownsHome: true)
        try first.setUp(chores: ["Dishes"])
        let chore = try #require(try first.chore("Dishes"))
        for age in [3.0, 119, 121] {
            first.context.insert(CompletionRecord(
                taskID: chore.id, householdID: chore.householdID, completedAt: TestTime.noon.addingTimeInterval(-.days(age))
            ))
        }
        try first.context.save()
        try await first.sync(with: cloud)
        #expect(cloud.names(of: .completion).count == 2)

        try await first.sync(with: cloud, at: TestTime.noon.addingTimeInterval(.days(20)))
        #expect(cloud.names(of: .completion).count == 1)
        #expect(try first.completions.count == 3)
    }
}
