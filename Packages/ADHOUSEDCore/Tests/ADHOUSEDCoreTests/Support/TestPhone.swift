import Foundation
import SwiftData
import Testing
@testable import ADHOUSEDCore

/// An iPhone with its own database, settings and clock that shares a home through a `FakeCloud`.
@MainActor
final class TestPhone {
    let context: ModelContext
    let preferences: ADHOUSEDPreferences
    let defaults: UserDefaults
    let removalLog: RemovalLog
    let ledgerFile: SyncLedgerFile
    /// How far this iPhone's clock is off.
    var clockError: TimeInterval = 0
    private(set) var timesToldAboutChanges = 0

    private let ownsHome: Bool
    private let suiteName = "adhoused.tests.\(UUID().uuidString)"

    init(ownsHome: Bool) throws {
        self.ownsHome = ownsHome
        let container = try SharedAppGroup.makeModelContainer(inMemory: true)
        context = ModelContext(container)
        defaults = UserDefaults(suiteName: suiteName) ?? .standard
        preferences = ADHOUSEDPreferences(defaults: defaults)
        removalLog = RemovalLog(defaults: defaults)
        ledgerFile = SyncLedgerFile(
            url: FileManager.default.temporaryDirectory.appendingPathComponent("\(suiteName).plist")
        )
    }

    deinit {
        UserDefaults.standard.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: ledgerFile.url)
    }

    // MARK: Syncing

    func join() throws {
        try ledgerFile.save(SyncLedger(zoneID: "home", isJoining: true))
    }

    func sync(with cloud: FakeCloud, at time: Date = TestTime.noon) async throws {
        cloud.now = time
        let ledger = ledgerFile.load(zoneID: "home", homeID: try home?.id) ?? SyncLedger(zoneID: "home")
        let engine = SyncEngine(
            zone: cloud,
            ownsHome: ownsHome,
            context: context,
            preferences: preferences,
            removalLog: removalLog,
            ledgerFile: ledgerFile,
            now: { time.addingTimeInterval(self.clockError) },
            wait: { _ in },
            tookInChanges: { self.timesToldAboutChanges += 1 }
        )
        try await engine.run(from: ledger)
    }

    /// Does something on this iPhone, at the time its own clock shows.
    @discardableResult
    func act<Value>(at time: Date = TestTime.noon, _ change: (ModelContext, Date) throws -> Value) throws -> Value {
        try RemovalLog.$current.withValue(removalLog) {
            try change(context, time.addingTimeInterval(clockError))
        }
    }

    // MARK: What's on it

    var home: Household? {
        get throws { try TaskActionService.home(in: context) }
    }

    var people: [HouseholdMember] {
        get throws { try TaskActionService.people(in: context) }
    }

    var chores: [ChoreTask] {
        get throws { try context.fetch(FetchDescriptor<ChoreTask>(sortBy: [SortDescriptor(\.title)])) }
    }

    var completions: [CompletionRecord] {
        get throws { try context.fetch(FetchDescriptor<CompletionRecord>(sortBy: [SortDescriptor(\.completedAt)])) }
    }

    var titles: [String] {
        get throws { try chores.map(\.title) }
    }

    func chore(_ title: String) throws -> ChoreTask? {
        try chores.first { $0.title == title }
    }

    /// The chore with this title. Ends the test if there is none.
    func find(_ title: String) throws -> ChoreTask {
        try #require(try chore(title), "There's no chore called \(title)")
    }

    var ledger: SyncLedger? {
        get throws { ledgerFile.load(zoneID: "home", homeID: try home?.id) }
    }
}

// MARK: - What people do with it

extension TestPhone {
    /// Checks off a chore.
    @discardableResult
    func finish(_ title: String, by person: UUID? = nil, at time: Date = TestTime.noon) throws -> CompletionRecord? {
        try act(at: time) { context, now in
            try TaskActionService.completeTask(
                taskID: find(title).id,
                byMemberID: person,
                enableWidgetUndoWindow: false,
                in: context,
                now: now
            )
        }
    }

    /// Takes back the last time a chore was done.
    func takeBack(_ title: String, at time: Date = TestTime.noon) throws {
        try act(at: time) { context, now in
            try TaskActionService.undoLastCompletion(taskID: find(title).id, in: context, now: now)
        }
    }

    func edit(_ title: String, at time: Date = TestTime.noon, _ change: (ChoreTask) -> Void) throws {
        try act(at: time) { context, now in
            let chore = try find(title)
            change(chore)
            chore.noteEdit(at: now)
            try context.save()
        }
    }

    /// Clears what has run out, the way the app does when it comes to the front. Returns how many chores had something.
    @discardableResult
    func clearExpired(at time: Date = TestTime.noon) throws -> Int {
        try act(at: time) { context, now in
            try TaskActionService.reconcileExpiredClaims(in: context, now: now)
        }
    }

    func delete(_ title: String, at time: Date = TestTime.noon) throws {
        try act(at: time) { context, now in
            try TaskActionService.deleteChore(taskID: find(title).id, in: context, now: now)
        }
    }
}

// MARK: - Homes to start with

extension TestPhone {
    /// A home with two people and some chores that haven't been touched for a week.
    func setUp(chores titles: [String], people names: [String] = ["Alex", "Sam"]) throws {
        let start = TestTime.noon.addingTimeInterval(-.days(7))
        let household = Household(name: "Our place", createdAt: start, updatedAt: start)
        context.insert(household)
        for (position, name) in names.enumerated() {
            context.insert(HouseholdMember(
                householdID: household.id,
                displayName: name,
                sortOrder: position,
                createdAt: start,
                updatedAt: start
            ))
        }
        for title in titles {
            context.insert(ChoreTask(householdID: household.id, title: title, createdAt: start))
        }
        preferences.hasCompletedOnboarding = true
        try context.save()
    }

    /// An iPhone with a home of its own that isn't shared.
    static func alone(with titles: [String], people names: [String] = ["Alex", "Sam"]) throws -> TestPhone {
        let phone = try TestPhone(ownsHome: true)
        try phone.setUp(chores: titles, people: names)
        return phone
    }

    /// Two iPhones that share the same home and are up to date.
    static func couple(sharing titles: [String], in cloud: FakeCloud) async throws -> (TestPhone, TestPhone) {
        let first = try TestPhone(ownsHome: true)
        try first.setUp(chores: titles)
        try await first.sync(with: cloud, at: TestTime.noon.addingTimeInterval(-.days(1)))
        let second = try TestPhone(ownsHome: false)
        try second.join()
        try await second.sync(with: cloud, at: TestTime.noon.addingTimeInterval(-.days(1)))
        return (first, second)
    }
}
