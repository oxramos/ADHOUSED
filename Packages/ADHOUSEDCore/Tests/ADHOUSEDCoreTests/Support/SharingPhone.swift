import Foundation
import SwiftData
import Testing
@testable import ADHOUSEDCore

/// An iPhone with an iCloud account that shares its home through the service, like the app does.
@MainActor
final class SharingPhone {
    let phone: TestPhone
    let account: FakeAccount
    let wait = FakeWait()
    /// What its clock shows.
    var now = TestTime.noon
    private(set) lazy var service = launch()

    init(_ name: String, in iCloud: FakeICloud) throws {
        phone = try TestPhone(ownsHome: true)
        account = FakeAccount(name, in: iCloud)
    }

    /// Starts the app again, which forgets everything that isn't stored.
    func relaunch() {
        service = launch()
    }

    private func launch() -> HouseholdCloudSyncService {
        HouseholdCloudSyncService(
            cloud: account,
            preferences: phone.preferences,
            defaults: phone.defaults,
            ledgerFile: phone.ledgerFile,
            openDatabase: { $0 },
            now: { [weak self] in self?.now ?? TestTime.noon },
            wait: wait.wait
        )
    }

    // MARK: What people do with it

    func sync() async throws {
        try await withOwnNotes { try await service.syncWithCloud(in: phone.context) }
    }

    /// Waits until a sync that went on by itself has written everything down.
    func finishSyncing() async throws {
        try await eventually { !service.isSyncing }
    }

    @discardableResult
    func invite() async throws -> URL {
        try await withOwnNotes { try await service.shareHome(in: phone.context).url }
    }

    func openInvitation(from other: SharingPhone) async throws {
        let owner = other.account.name
        try await withOwnNotes {
            try await service.join(
                HomeLink(ownerName: owner == account.name ? nil : owner, url: FakeAccount.url(of: owner)),
                in: phone.context
            ) { [account] _ in try account.join(homeOf: owner) }
        }
    }

    func leave() async throws {
        try await withOwnNotes { try await service.leaveSharedHome(in: phone.context) }
    }

    func stopSharing() async throws {
        try await withOwnNotes { try await service.stopSharing(in: phone.context) }
    }

    /// Clears the home from this iPhone like the button in Settings does.
    func startOver() throws {
        for chore in try phone.chores { phone.context.delete(chore) }
        for person in try phone.people { phone.context.delete(person) }
        try phone.home.map(phone.context.delete)
        try phone.context.save()
        service.forgetSharedHome()
        phone.removalLog.clear()
        phone.preferences.hasCompletedOnboarding = false
    }

    func change(_ change: (ModelContext, Date) throws -> Void) throws {
        try phone.act(at: now, change)
    }

    func addChore(_ title: String) throws {
        try change { context, now in
            guard let home = try phone.home else { return }
            context.insert(ChoreTask(householdID: home.id, title: title, createdAt: now))
            try context.save()
        }
    }

    // MARK: What's on it

    var titles: [String] {
        get throws { try phone.titles }
    }

    /// Deleted chores are noted on the iPhone where that happened.
    private func withOwnNotes<Value>(_ work: () async throws -> Value) async throws -> Value {
        try await RemovalLog.$current.withValue(phone.removalLog) { try await work() }
    }
}

/// Waits for work that goes on by itself.
@MainActor
func eventually(
    _ condition: () throws -> Bool,
    sourceLocation: SourceLocation = #_sourceLocation
) async throws {
    for _ in 1...500 {
        if try condition() { return }
        try await Task.sleep(for: .milliseconds(10))
    }
    Issue.record("It never happened", sourceLocation: sourceLocation)
}
