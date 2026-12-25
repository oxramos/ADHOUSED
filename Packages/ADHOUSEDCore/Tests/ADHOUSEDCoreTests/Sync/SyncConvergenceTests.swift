import Foundation
import SwiftData
import Testing
@testable import ADHOUSEDCore

/// Two or three people use the same home for a day: they edit, finish, take back, add and delete chores in random
/// order, even while a sync is on its way. They sync whenever they like and lose their connection now and then, and
/// one clock is off. In the end all of them have the same home.
@MainActor
@Suite("Sync: a random day")
struct SyncConvergenceTests {
    @Test("All iPhones end up with the same home and nobody's changes are lost", arguments: 1...12)
    func randomDay(seed: Int) async throws {
        try await RandomDay(seed: seed).run()
    }
}

@MainActor
private final class RandomDay {
    private let cloud = FakeCloud()
    private var random: SeededRandom
    private var time = TestTime.noon
    private let hasThirdPerson: Bool
    private var phones: [TestPhone] = []
    private var isInterrupted = false

    /// Everyone changes something else about the chores: titles, first steps or minutes. So no edit competes with
    /// another one, and each has to survive.
    private var titles: [UUID: String] = [:]
    private var firstSteps: [UUID: String] = [:]
    private var minutes: [UUID: Int] = [:]
    private var deleted: Set<UUID> = []
    private var done: Set<UUID> = []

    init(seed: Int) {
        random = SeededRandom(seed: UInt64(seed))
        cloud.pageSize = [3, 10, 100][seed % 3]
        hasThirdPerson = seed.isMultiple(of: 4)
    }

    func run() async throws {
        let (first, second) = try await TestPhone.couple(sharing: (1...6).map { "Chore \($0)" }, in: cloud)
        for chore in try first.chores { titles[chore.id] = chore.title }
        second.clockError = [-.hours(3), .minutes(7), 0].randomElement(using: &random) ?? 0
        phones = [first, second]
        if hasThirdPerson {
            let third = try TestPhone(ownsHome: false)
            try third.join()
            try await third.sync(with: cloud, at: time)
            phones.append(third)
        }

        for _ in 1...80 {
            time.addTimeInterval(Double.random(in: 20...1200, using: &random))
            let index = Int.random(in: phones.indices, using: &random)
            if Int.random(in: 1...3, using: &random) == 1 {
                try await sync(index)
            } else {
                try change(phones[index], as: index)
            }
        }

        cloud.failure = { _ in nil }
        cloud.whileReading = {}
        cloud.whileSaving = {}
        for phone in phones + phones + phones {
            time.addTimeInterval(60)
            try await phone.sync(with: cloud, at: time)
        }
        for phone in phones.dropFirst() { try compare(first, phone) }
        try check(first)
        if abs(second.clockError) < .hours(1) { try checkLastDone(on: first) }

        let sent = cloud.savedNames.count
        for phone in phones { try await phone.sync(with: cloud, at: time) }
        #expect(cloud.savedNames.count == sent, "A home that didn't change isn't sent again")
    }

    private func sync(_ index: Int) async throws {
        let luck = Int.random(in: 1...10, using: &random)
        cloud.failure = { _ in luck == 1 ? .offline : nil }
        cloud.lostAnswer = [2: .offline, 3: .busy(retryAfter: nil)][luck]
        cloud.whileReading = { try await self.interrupt(index) }
        cloud.whileSaving = { try await self.interrupt(index) }
        do {
            try await phones[index].sync(with: cloud, at: time)
        } catch CloudSyncError.offline, CloudSyncError.tooManyChanges {
            // The next one catches up.
        }
        cloud.lostAnswer = nil
    }

    /// Life goes on while a request is on its way: the same person changes something, or someone else syncs.
    private func interrupt(_ index: Int) async throws {
        guard !isInterrupted, Int.random(in: 1...4, using: &random) == 1 else { return }
        isInterrupted = true
        defer { isInterrupted = false }
        time.addTimeInterval(5)
        if Bool.random(using: &random) {
            try change(phones[index], as: index)
        } else {
            let other = (index + 1) % phones.count
            try change(phones[other], as: other)
            try? await phones[other].sync(with: cloud, at: time)
        }
    }

    private func change(_ phone: TestPhone, as person: Int) throws {
        let chore = try phone.chores.randomElement(using: &random)
        let number = Int.random(in: 1000...9999, using: &random)
        let kind = Int.random(in: 1...12, using: &random)
        try phone.act(at: time) { context, now in
            switch kind {
            case 1:
                let home = try #require(try phone.home)
                let new = ChoreTask(householdID: home.id, title: "New \(number)", createdAt: now)
                context.insert(new)
                try context.save()
                titles[new.id] = new.title
            case 2 where try phone.chores.count > 3:
                guard let chore else { return }
                deleted.insert(chore.id)
                try TaskActionService.deleteChore(taskID: chore.id, in: context, now: now)
            case 3...6:
                guard let chore else { return }
                edit(chore, as: person, number: number)
                chore.noteEdit(at: now)
                try context.save()
            case 7...10:
                guard let chore else { return }
                let completion = try TaskActionService.completeTask(
                    taskID: chore.id, byMemberID: try phone.people[person % 2].id,
                    enableWidgetUndoWindow: false, in: context, now: now
                )
                if let completion { done.insert(completion.id) }
            default:
                guard let completion = try phone.completions.randomElement(using: &random) else { return }
                done.remove(completion.id)
                try TaskActionService.undoLastCompletion(
                    taskID: completion.taskID, explicitCompletionID: completion.id, in: context, now: now
                )
            }
        }
    }

    private func edit(_ chore: ChoreTask, as person: Int, number: Int) {
        switch person {
        case 0:
            chore.title = "Title \(number)"
            titles[chore.id] = chore.title
        case 1:
            chore.firstStep = "Step \(number)"
            firstSteps[chore.id] = chore.firstStep
        default:
            chore.estimatedMinutes = number
            minutes[chore.id] = number
        }
    }

    // MARK: The evening

    private func compare(_ phone: TestPhone, _ other: TestPhone) throws {
        let values = try [phone, other].map { phone in
            Dictionary(try phone.chores.map { ($0.id, $0.syncRecord.values) }, uniquingKeysWith: { first, _ in first })
        }
        #expect(values[0] == values[1])
        #expect(try phone.completions.map(\.id) == other.completions.map(\.id))
    }

    private func check(_ phone: TestPhone) throws {
        let chores = Dictionary(try phone.chores.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for (id, title) in titles where !deleted.contains(id) { #expect(chores[id]?.title == title) }
        for (id, step) in firstSteps where !deleted.contains(id) { #expect(chores[id]?.firstStep == step) }
        for (id, count) in minutes where !deleted.contains(id) { #expect(chores[id]?.estimatedMinutes == count) }
        #expect(Set(try phone.completions.map(\.id)).isSubset(of: done))
    }

    /// The chores agree with the history about when they were done last. One that was deleted and came back can have
    /// missed something.
    private func checkLastDone(on phone: TestPhone) throws {
        for chore in try phone.chores where !deleted.contains(chore.id) {
            let last = try phone.completions.last { $0.taskID == chore.id }
            #expect(chore.lastCompletedAt.map(SyncValue.init) == last.map { SyncValue($0.completedAt) })
        }
    }
}

/// SplitMix64, so a failing day can be repeated.
private struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}
