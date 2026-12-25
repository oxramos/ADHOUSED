import Foundation
import SwiftData
import Testing
@testable import ADHOUSEDCore

@Suite("When the app syncs")
@MainActor
struct SyncServiceTests {
    private let iCloud = FakeICloud()

    @Test("Several changes in a row make one sync")
    func burst() async throws {
        let alex = try await sharingPhone()
        let home = try #require(alex.account.home)
        let readsBefore = home.readCount
        alex.wait.skips = 0
        for title in ["Vacuum", "Windows", "Mirrors"] {
            try alex.addChore(title)
            alex.service.pushChangesIfConnected(in: alex.phone.context)
        }
        try await eventually { alex.wait.isWaiting }
        #expect(alex.wait.lengths == [1])

        alex.wait.end()
        try await eventually { home.names(of: .chore).count == 4 }
        try await alex.finishSyncing()
        #expect(home.readCount == readsBefore + 1)
    }

    @Test("A change made while a sync is going on goes out right after it")
    func changeDuringSync() async throws {
        let alex = try await sharingPhone()
        let home = try #require(alex.account.home)
        try alex.addChore("Vacuum")
        var isFirst = true
        home.whileSaving = { [weak alex] in
            guard isFirst, let alex else { return }
            isFirst = false
            try alex.addChore("Windows")
            alex.service.pushChangesIfConnected(in: alex.phone.context)
        }
        try await alex.sync()
        try await eventually { home.names(of: .chore).count == 3 }
        try await alex.finishSyncing()
    }

    @Test("Everyone who asks before a sync starts gets the same one")
    func sharedSync() async throws {
        let alex = try await sharingPhone()
        let home = try #require(alex.account.home)
        let readsBefore = home.readCount
        async let first: Void = alex.sync()
        async let second: Void = alex.sync()
        async let third: Void = alex.sync()
        _ = try await (first, second, third)
        #expect(home.readCount == readsBefore + 1)
    }

    @Test("After a passing problem the app tries again by itself, less and less often")
    func retries() async throws {
        let alex = try await sharingPhone()
        alex.account.isOffline = true
        await #expect(throws: CloudSyncError.offline) { try await alex.sync() }
        #expect(alex.service.lastSyncErrorMessage == CloudSyncError.offline.localizedDescription)
        #expect(alex.service.status == .sharing)

        for length in [60, 120, 240, 480, 900, 900] {
            try await eventually { alex.wait.isWaiting }
            #expect(alex.wait.lengths.last == TimeInterval(length))
            alex.wait.end()
        }
        try await eventually { alex.wait.isWaiting }

        try alex.addChore("Vacuum")
        alex.account.isOffline = false
        alex.wait.end()
        try await eventually { alex.service.lastSyncErrorMessage == nil }
        #expect(alex.account.home?.names(of: .chore).count == 2)
        #expect(!alex.wait.isWaiting)
    }

    @Test("Once a sync works, nothing is tried again")
    func noMoreRetries() async throws {
        let alex = try await sharingPhone()
        alex.account.isOffline = true
        await #expect(throws: CloudSyncError.offline) { try await alex.sync() }
        try await eventually { alex.wait.isWaiting }
        alex.account.isOffline = false
        try await alex.sync()

        let home = try #require(alex.account.home)
        let reads = home.readCount
        alex.wait.end()
        try await Task.sleep(for: .milliseconds(50))
        #expect(home.readCount == reads)
    }

    @Test("When iCloud says how long to wait, the app doesn't ask any sooner")
    func requestedWait() async throws {
        let alex = try await sharingPhone()
        alex.account.home?.failure = { _ in .busy(retryAfter: 1800) }
        await #expect(throws: CloudSyncError.busy(retryAfter: 1800)) { try await alex.sync() }
        try await eventually { alex.wait.isWaiting }
        #expect(alex.wait.lengths.last == 1800)

        alex.account.home?.failure = { _ in nil }
        alex.wait.end()
        try await eventually { alex.service.lastSyncErrorMessage == nil }
    }

    @Test("A problem that waiting doesn't solve isn't tried again")
    func lastingProblem() async throws {
        let alex = try await sharingPhone()
        try alex.addChore("Vacuum")
        alex.account.home?.failure = { if case .save = $0 { .storageFull } else { nil } }
        await #expect(throws: CloudSyncError.storageFull) { try await alex.sync() }
        #expect(alex.service.lastSyncErrorMessage == CloudSyncError.storageFull.localizedDescription)
        #expect(!alex.wait.isWaiting)
    }

    @Test("Signing out shows up in the status, and signing in again clears it")
    func signedOut() async throws {
        let alex = try await sharingPhone()
        alex.account.home?.failure = { _ in .unavailable(.signedOut) }
        await #expect(throws: CloudSyncError.unavailable(.signedOut)) { try await alex.sync() }
        #expect(alex.service.status == .unavailable(.signedOut))

        alex.account.home?.failure = { _ in nil }
        try await alex.sync()
        #expect(alex.service.status == .sharing)
        #expect(alex.service.lastSyncErrorMessage == nil)
    }

    @Test("The time of the last sync survives closing the app")
    func lastSynced() async throws {
        let alex = try await sharingPhone()
        alex.now = TestTime.noon.addingTimeInterval(.hours(3))
        try await alex.sync()
        alex.relaunch()
        #expect(alex.service.lastSyncedAt == alex.now)
    }

    @Test("Without iCloud, chores work and nothing is reported as broken")
    func withoutICloud() async throws {
        let phone = try TestPhone(ownsHome: true)
        try phone.setUp(chores: ["Dishes"])
        let service = HouseholdCloudSyncService(cloud: nil, preferences: phone.preferences, defaults: phone.defaults)
        try await service.syncWithCloud(in: phone.context)
        service.pushChangesIfConnected(in: phone.context)
        await service.checkAvailability()
        await service.refreshPeople()
        #expect(service.status == .unavailable(.notInThisBuild))
        #expect(service.lastSyncErrorMessage == nil)
        await #expect(throws: CloudSyncError.unavailable(.notInThisBuild)) {
            try await service.shareHome(in: phone.context)
        }
    }

    @Test("A home on an iPhone that shares nothing never gets to iCloud")
    func notShared() async throws {
        let alex = try SharingPhone("alex", in: iCloud)
        try alex.phone.setUp(chores: ["Dishes"])
        try await alex.sync()
        alex.service.pushChangesIfConnected(in: alex.phone.context)
        #expect(alex.account.home == nil)
        #expect(alex.service.lastSyncedAt == nil)
        #expect(!alex.wait.isWaiting)
    }

    @Test("While the database can't be opened, nothing is compared with iCloud")
    func brokenDatabase() async throws {
        let alex = try await sharingPhone()
        let service = HouseholdCloudSyncService(
            cloud: alex.account,
            preferences: alex.phone.preferences,
            defaults: alex.phone.defaults,
            ledgerFile: alex.phone.ledgerFile,
            openDatabase: { _ in throw CloudSyncError.databaseUnavailable }
        )
        let standIn = try SharedAppGroup.makeModelContainer(inMemory: true).mainContext
        await #expect(throws: CloudSyncError.databaseUnavailable) { try await service.syncWithCloud(in: standIn) }
        #expect(alex.account.home?.names(of: .chore).count == 1)
        #expect(service.status == .sharing)
    }

    /// Alex shares a home with one chore.
    private func sharingPhone() async throws -> SharingPhone {
        let alex = try SharingPhone("alex", in: iCloud)
        try alex.phone.setUp(chores: ["Dishes"])
        try await alex.invite()
        return alex
    }
}
