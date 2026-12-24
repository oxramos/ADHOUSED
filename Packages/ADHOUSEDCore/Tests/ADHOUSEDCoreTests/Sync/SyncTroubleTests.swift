import Foundation
import SwiftData
import Testing
@testable import ADHOUSEDCore

/// Lost connections, races, old app versions and full iCloud storage. Whatever happens, nobody's changes get lost.
@MainActor
@Suite("Sync: when something goes wrong")
struct SyncTroubleTests {
    private let cloud = FakeCloud()

    private func time(_ minutes: Double) -> Date {
        TestTime.noon.addingTimeInterval(minutes * 60)
    }

    // MARK: Reading

    @Test("Many chores arrive page by page")
    func pages() async throws {
        cloud.pageSize = 7
        let titles = (10..<40).map { "Chore \($0)" }
        let (first, second) = try await TestPhone.couple(sharing: titles, in: cloud)
        #expect(try second.titles == titles)
        #expect(try first.titles == titles)
    }

    @Test("When one page can't be read, nothing is merged and nothing is sent")
    func missingPage() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Dishes", "Vacuum", "Trash"], in: cloud)
        for title in ["Dishes", "Vacuum", "Trash"] {
            try first.edit(title, at: time(1)) { $0.title = "\(title) 2" }
        }
        try await first.sync(with: cloud, at: time(1))
        try second.edit("Dishes", at: time(2)) { $0.title = "Do the dishes" }

        cloud.pageSize = 2
        var pages = 0
        cloud.failure = { request in
            guard case .read = request else { return nil }
            pages += 1
            return pages == 2 ? .offline : nil
        }
        let sent = cloud.savedNames.count
        await #expect(throws: CloudSyncError.offline) { try await second.sync(with: cloud, at: time(3)) }
        #expect(cloud.savedNames.count == sent)
        #expect(try second.titles == ["Do the dishes", "Trash", "Vacuum"])

        cloud.failure = { _ in nil }
        try await second.sync(with: cloud, at: time(4))
        try await first.sync(with: cloud, at: time(5))
        #expect(try second.titles == ["Do the dishes", "Trash 2", "Vacuum 2"])
        #expect(try first.titles == ["Do the dishes", "Trash 2", "Vacuum 2"])
    }

    @Test("When iCloud forgot how far this iPhone had read, everything is compared again")
    func expiredToken() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Dishes", "Vacuum"], in: cloud)
        try first.edit("Dishes", at: time(1)) { $0.title = "Do the dishes" }
        try second.edit("Vacuum", at: time(1)) { $0.title = "Vacuum upstairs" }
        try await first.sync(with: cloud, at: time(2))

        cloud.oldestToken = 1000
        try await second.sync(with: cloud, at: time(3))
        cloud.oldestToken = 0
        try await first.sync(with: cloud, at: time(4))
        for phone in [first, second] {
            #expect(try phone.titles == ["Do the dishes", "Vacuum upstairs"])
        }
    }

    // MARK: Sending

    @Test("When someone else is faster, their change is merged and nothing is overwritten")
    func overtaken() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Dishes"], in: cloud)
        let name = CloudKind.chore.name(for: try #require(try first.chore("Dishes")).id)
        try first.edit("Dishes", at: time(1)) { $0.title = "Do the dishes" }

        var hasInterfered = false
        cloud.whileSaving = { [cloud] in
            guard !hasInterfered else { return }
            hasInterfered = true
            cloud.overwrite(name, kind: .chore, values: [
                "firstStep": .text("Fill the sink"), "updatedAt": SyncValue(time(1.5))
            ])
        }
        try await first.sync(with: cloud, at: time(2))
        cloud.whileSaving = {}
        try await second.sync(with: cloud, at: time(3))
        for phone in [first, second] {
            #expect(try phone.chore("Do the dishes")?.firstStep == "Fill the sink")
        }
    }

    @Test("Someone who keeps changing the same chore can't make the sync run forever")
    func alwaysOvertaken() async throws {
        let (first, _) = try await TestPhone.couple(sharing: ["Dishes"], in: cloud)
        let name = CloudKind.chore.name(for: try #require(try first.chore("Dishes")).id)
        try first.edit("Dishes", at: time(1)) { $0.title = "Do the dishes" }
        var count = 0
        cloud.whileSaving = { [cloud] in
            count += 1
            cloud.overwrite(name, kind: .chore, values: ["estimatedMinutes": .number(count), "updatedAt": SyncValue(time(2))])
        }
        await #expect(throws: CloudSyncError.tooManyChanges) { try await first.sync(with: cloud, at: time(2)) }

        cloud.whileSaving = {}
        try await first.sync(with: cloud, at: time(3))
        #expect(cloud[name]?.values["title"] == .text("Do the dishes"))
        #expect(cloud[name]?.values["estimatedMinutes"] == .number(count))
    }

    @Test("A change made while a sync is on its way goes out with the next one")
    func editWhileSending() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Dishes"], in: cloud)
        try first.edit("Dishes", at: time(1)) { $0.title = "Do the dishes" }
        var hasEdited = false
        cloud.whileSaving = {
            guard !hasEdited else { return }
            hasEdited = true
            try first.edit("Do the dishes", at: time(2)) { $0.title = "Dishes and counter" }
        }
        try await first.sync(with: cloud, at: time(2))
        #expect(try first.titles == ["Dishes and counter"])

        cloud.whileSaving = {}
        try await first.sync(with: cloud, at: time(3))
        try await second.sync(with: cloud, at: time(3))
        #expect(try second.titles == ["Dishes and counter"])
    }

    @Test("A completion counts once, even when iCloud's answer got lost")
    func lostAnswer() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Dishes"], in: cloud)
        try first.finish("Dishes", at: time(1))
        cloud.lostAnswer = .offline
        await #expect(throws: CloudSyncError.offline) { try await first.sync(with: cloud, at: time(2)) }
        try await first.sync(with: cloud, at: time(3))
        try await second.sync(with: cloud, at: time(3))
        for phone in [first, second] {
            #expect(try phone.chore("Dishes")?.totalCompletionsCount == 1)
            #expect(try phone.completions.count == 1)
        }
    }

    @Test("Taking back a completion counts, even if iCloud never said that the completion arrived")
    func lostAnswerThenUndo() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Dishes"], in: cloud)
        try first.finish("Dishes", at: time(1))
        cloud.lostAnswer = .offline
        await #expect(throws: CloudSyncError.offline) { try await first.sync(with: cloud, at: time(2)) }
        try first.takeBack("Dishes", at: time(3))
        try await first.sync(with: cloud, at: time(4))
        try await second.sync(with: cloud, at: time(4))
        for phone in [first, second] {
            #expect(try phone.chore("Dishes")?.lastCompletedAt == nil)
            #expect(try phone.chore("Dishes")?.totalCompletionsCount == 0)
            #expect(try phone.completions.isEmpty)
        }
    }

    @Test("Trying again after a lost answer doesn't undo what was changed in between")
    func undoWhileTryingAgain() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Dishes"], in: cloud)
        try first.finish("Dishes", at: time(1))
        cloud.lostAnswer = .busy(retryAfter: nil)
        var tries = 0
        cloud.whileSaving = {
            tries += 1
            if tries == 2 { try first.takeBack("Dishes", at: time(2)) }
        }
        try await first.sync(with: cloud, at: time(2))
        cloud.whileSaving = {}
        try await first.sync(with: cloud, at: time(3))
        try await second.sync(with: cloud, at: time(3))
        for phone in [first, second] {
            #expect(try phone.chore("Dishes")?.lastCompletedAt == nil)
            #expect(try phone.completions.isEmpty)
        }
    }

    @Test("Changes made without a connection go out later")
    func offline() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Dishes", "Vacuum"], in: cloud)
        cloud.failure = { _ in .offline }
        try first.finish("Dishes", at: time(1))
        await #expect(throws: CloudSyncError.offline) { try await first.sync(with: cloud, at: time(1)) }
        try first.edit("Vacuum", at: time(2)) { $0.title = "Vacuum upstairs" }
        await #expect(throws: CloudSyncError.offline) { try await first.sync(with: cloud, at: time(2)) }

        cloud.failure = { _ in nil }
        try await first.sync(with: cloud, at: time(3))
        try await second.sync(with: cloud, at: time(4))
        #expect(try second.chore("Dishes")?.lastCompletedAt == time(1))
        #expect(try second.chore("Vacuum upstairs") != nil)
    }

    @Test("A busy iCloud is asked again after a moment, but not for long")
    func busy() async throws {
        let phone = try TestPhone(ownsHome: true)
        try phone.setUp(chores: ["Dishes"])
        var requests = 0
        cloud.failure = { _ in
            requests += 1
            return requests < 3 ? .busy(retryAfter: 5) : nil
        }
        try await phone.sync(with: cloud)
        #expect(cloud.names(of: .chore).count == 1)

        cloud.failure = { _ in .busy(retryAfter: 600) }
        await #expect(throws: CloudSyncError.busy(retryAfter: 600)) { try await phone.sync(with: cloud) }
    }

    @Test("A batch that's too large for iCloud goes out in smaller ones")
    func largeBatches() async throws {
        let phone = try TestPhone(ownsHome: true)
        try phone.setUp(chores: (0..<50).map { "Chore \($0)" })
        cloud.failure = { request in
            if case .save(let records) = request, records.count > 20 { return .tooLarge }
            return nil
        }
        try await phone.sync(with: cloud)
        #expect(cloud.names(of: .chore).count == 50)
    }

    @Test("A chore never arrives before the person it's meant for")
    func peopleFirst() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Dishes"], in: cloud)
        let robin = HouseholdMember(householdID: try #require(try first.home).id, displayName: "Robin", sortOrder: 2)
        try first.act(at: time(1)) { context, now in
            context.insert(robin)
            let chore = try #require(try first.chore("Dishes"))
            chore.assignmentMode = .assigned
            chore.assignedMemberIDs = [robin.id]
            chore.noteEdit(at: now)
            try context.save()
        }
        cloud.refusal = { $0.kind == CloudKind.person.rawValue ? .storageFull : nil }
        await #expect(throws: CloudSyncError.storageFull) { try await first.sync(with: cloud, at: time(1)) }
        try await second.sync(with: cloud, at: time(2))
        try second.act(at: time(2)) { context, now in
            try TaskActionService.reconcileExpiredClaims(in: context, now: now)
        }
        try await second.sync(with: cloud, at: time(3))

        cloud.refusal = { _ in nil }
        try await first.sync(with: cloud, at: time(4))
        try await second.sync(with: cloud, at: time(5))
        for phone in [first, second] {
            #expect(try phone.chore("Dishes")?.assignedMemberIDs == [robin.id])
        }
    }

    @Test("When iCloud doesn't know shared history yet, chores sync anyway and history follows a day later")
    func historyRefused() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Dishes", "Vacuum"], in: cloud)
        cloud.refusal = { [CloudKind.completion.rawValue, CloudKind.removal.rawValue].contains($0.kind) ? .failed(code: 12) : nil }
        try first.finish("Dishes", at: time(1))
        let vacuum = try #require(try first.chore("Vacuum")).id
        try first.act(at: time(1)) { context, now in
            try TaskActionService.deleteChore(taskID: vacuum, in: context, now: now)
        }
        try await first.sync(with: cloud, at: time(2))
        try await second.sync(with: cloud, at: time(2))
        #expect(try second.chore("Dishes")?.lastCompletedAt == time(1))
        #expect(try second.chore("Vacuum")?.isArchived == true)
        #expect(try second.completions.isEmpty)

        cloud.refusal = { _ in nil }
        try await first.sync(with: cloud, at: time(1).addingTimeInterval(.hours(25)))
        try await second.sync(with: cloud, at: time(1).addingTimeInterval(.hours(26)))
        #expect(try second.completions.count == 1)
        #expect(try second.chore("Vacuum") == nil)
    }

    // MARK: Version 1 in the same home

    @Test("Version 1 sending old copies of everything doesn't undo anyone's changes")
    func staleOverwrite() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Dishes"], in: cloud)
        let name = CloudKind.chore.name(for: try #require(try first.chore("Dishes")).id)
        let oldCopy = try #require(cloud[name]).values
        try first.edit("Dishes", at: time(1)) { $0.title = "Do the dishes" }
        try first.finish("Do the dishes", at: time(2))
        try await first.sync(with: cloud, at: time(2))
        try await second.sync(with: cloud, at: time(3))

        cloud.overwrite(name, kind: .chore, values: oldCopy)
        try await second.sync(with: cloud, at: time(4))
        try await first.sync(with: cloud, at: time(5))
        for phone in [first, second] {
            #expect(try phone.chore("Do the dishes")?.lastCompletedAt == time(2))
        }
        #expect(cloud[name]?.values["title"] == .text("Do the dishes"))
        #expect(cloud[name]?.values["totalCompletionsCount"] == .number(1))
    }

    @Test("Values that a newer app version added stay in iCloud")
    func unknownValues() async throws {
        let (first, _) = try await TestPhone.couple(sharing: ["Dishes"], in: cloud)
        let name = CloudKind.chore.name(for: try #require(try first.chore("Dishes")).id)
        cloud.overwrite(name, kind: .chore, values: ["photo": .text("sink.jpg")])
        cloud.overwrite("Mystery-1", kind: .chore, values: ["title": .text("?")])
        try first.edit("Dishes", at: time(1)) { $0.title = "Do the dishes" }
        try await first.sync(with: cloud, at: time(2))
        #expect(cloud[name]?.values["photo"] == .text("sink.jpg"))
        #expect(cloud[name]?.values["title"] == .text("Do the dishes"))
        #expect(try first.chores.count == 1)
    }

    // MARK: On this iPhone

    @Test("Edits that weren't saved yet are kept when the merge can't be saved")
    func failedSave() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Dishes", "Vacuum"], in: cloud)
        try first.edit("Dishes", at: time(1)) { $0.title = "Do the dishes" }
        try await first.sync(with: cloud, at: time(1))

        try second.chore("Vacuum")?.title = "Vacuum upstairs"
        try second.chore("Vacuum")?.noteEdit(at: time(2))
        try await second.sync(with: cloud, at: time(3))
        #expect(try second.titles == ["Do the dishes", "Vacuum upstairs"])
        #expect(!second.context.hasChanges)
    }

    @Test("Without its notes about iCloud, an iPhone compares everything again and loses nothing")
    func lostLedger() async throws {
        let (first, second) = try await TestPhone.couple(sharing: ["Dishes", "Vacuum"], in: cloud)
        try second.finish("Dishes", at: time(1))
        try await second.sync(with: cloud, at: time(1))
        second.ledgerFile.delete()
        try first.edit("Vacuum", at: time(2)) { $0.title = "Vacuum upstairs" }
        try await first.sync(with: cloud, at: time(2))
        try await second.sync(with: cloud, at: time(3))
        #expect(try second.titles == ["Dishes", "Vacuum upstairs"])
        #expect(try second.chore("Dishes")?.totalCompletionsCount == 1)
        #expect(try second.completions.count == 1)
    }

    @Test("A cancelled sync writes nothing down")
    func cancelled() async throws {
        let phone = try TestPhone(ownsHome: true)
        try phone.setUp(chores: ["Dishes"])
        let task = Task { try await phone.sync(with: cloud) }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(try phone.ledger == nil)
    }
}
