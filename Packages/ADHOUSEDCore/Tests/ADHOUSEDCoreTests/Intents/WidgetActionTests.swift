import Foundation
import SwiftData
import Testing
@testable import ADHOUSEDCore

/// These buttons work on the iPhone's own database, so every test here adds a home to it and takes it out again.
@Suite("Buttons in widgets", .serialized)
@MainActor
struct WidgetActionTests {
    private func withChore(
        _ scheduleMode: ScheduleMode = .rollingFromLastDone,
        _ check: (ChoreTask) async throws -> Void
    ) async throws {
        let context = SharedAppGroup.sharedModelContainer.mainContext
        let household = Household(name: "Widget test")
        let person = HouseholdMember(householdID: household.id, displayName: "Alex")
        let chore = ChoreTask(householdID: household.id, title: "Wipe the counters", scheduleMode: scheduleMode)
        context.insert(household)
        context.insert(person)
        context.insert(chore)
        try context.save()

        let choreID = chore.id
        defer {
            for record in (try? context.fetch(FetchDescriptor<CompletionRecord>())) ?? [] where record.taskID == choreID {
                context.delete(record)
            }
            for event in (try? context.fetch(FetchDescriptor<DeferralEvent>())) ?? [] where event.taskID == choreID {
                context.delete(event)
            }
            context.delete(chore)
            context.delete(person)
            context.delete(household)
            try? context.save()
        }
        // What is taken back here is nobody else's business.
        let defaults = try #require(UserDefaults(suiteName: "adhoused.tests.widgets"))
        defer { UserDefaults.standard.removePersistentDomain(forName: "adhoused.tests.widgets") }
        try await RemovalLog.$current.withValue(RemovalLog(defaults: defaults)) { try await check(chore) }
    }

    @Test("The app has one database, whoever asks for it")
    func sharedDatabase() {
        #expect(SharedAppGroup.sharedModelContainer === SharedAppGroup.sharedModelContainer)
        #expect(SharedAppGroup.sharedModelContainer === SharedStore.shared.container)
    }

    @Test("Done can be undone right there, and an impatient second tap counts once")
    func doneAndUndo() async throws {
        try await withChore { chore in
            _ = try await CompleteTaskIntent(taskIDString: chore.id.uuidString, fromWidgetUndoable: true).perform()
            _ = try await CompleteTaskIntent(taskIDString: chore.id.uuidString, fromWidgetUndoable: true).perform()
            #expect(chore.lastCompletedAt != nil)
            #expect(chore.totalCompletionsCount == 1)
            #expect(chore.hasActiveUndoGraceWindow())

            _ = try await UndoCompleteTaskIntent(taskIDString: chore.id.uuidString).perform()
            #expect(chore.lastCompletedAt == nil)
            #expect(chore.totalCompletionsCount == 0)
            #expect(!chore.hasActiveUndoGraceWindow())
        }
    }

    @Test("Later puts a chore off, and taking one makes it someone's")
    func laterAndTaking() async throws {
        try await withChore { chore in
            _ = try await SnoozeChoreIntent(taskIDString: chore.id.uuidString).perform()
            #expect(!FreshnessCalculator.snapshot(for: chore).isActionableToday)
        }
        try await withChore(.flexibleWhenAble) { chore in
            _ = try await ClaimTaskIntent(taskIDString: chore.id.uuidString).perform()
            #expect(chore.claimedByMemberID != nil)
            _ = try await ClaimTaskIntent(taskIDString: chore.id.uuidString).perform()
            #expect(chore.claimedByMemberID == nil)
        }
    }

    @Test("A button for a chore that's gone says so")
    func missingChore() async {
        await #expect(throws: ChoreIntentError.self) {
            _ = try await CompleteTaskIntent(taskIDString: UUID().uuidString).perform()
        }
        await #expect(throws: ChoreIntentError.self) {
            _ = try await UndoCompleteTaskIntent(taskIDString: "").perform()
        }
    }

    @Test("Widgets can show every room")
    func rooms() {
        #expect(Set(WidgetRoomOption.allCases.map(\.roomCategory)) == Set(RoomCategory.allCases))
    }
}
