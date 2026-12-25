import Foundation
import SwiftData
import Testing
@testable import ADHOUSEDCore

@Suite("Leaving a home and stopping to share it")
@MainActor
struct LeavingTests {
    private let iCloud = FakeICloud()

    @Test("Whoever leaves keeps a copy, and the others get their last changes")
    func leave() async throws {
        let (alex, sam) = try await couple()
        try sam.addChore("Vacuum")
        try await sam.leave()
        #expect(sam.service.status == .notShared)
        #expect(try sam.titles == ["Dishes", "Laundry", "Vacuum"])
        #expect(try await sam.account.joinedHomes().isEmpty)

        try await alex.sync()
        #expect(try alex.titles == ["Dishes", "Laundry", "Vacuum"])
        try alex.addChore("Windows")
        try await alex.sync()
        try await sam.sync()
        #expect(sam.service.status == .notShared)
        #expect(try sam.titles == ["Dishes", "Laundry", "Vacuum"])
    }

    @Test("Leaving works offline, and iCloud hears about it later")
    func leaveOffline() async throws {
        let (_, sam) = try await couple()
        sam.account.isOffline = true
        try await sam.leave()
        #expect(sam.service.status == .notShared)

        sam.account.isOffline = false
        sam.relaunch()
        try await sam.sync()
        #expect(sam.service.status == .notShared)
        #expect(try await sam.account.joinedHomes().isEmpty)
    }

    @Test("A home that iCloud still lists for a while doesn't come back")
    func staleList() async throws {
        let (_, sam) = try await couple()
        sam.account.listsLeftHomes = true
        try await sam.leave()
        sam.relaunch()
        try await sam.sync()
        #expect(sam.service.status == .notShared)
    }

    @Test("Someone who doesn't want the home they were invited to doesn't get its chores")
    func leaveBeforeTheFirstSync() async throws {
        let alex = try SharingPhone("alex", in: iCloud)
        try alex.phone.setUp(chores: ["Dishes"])
        try await alex.invite()
        let sam = try SharingPhone("sam", in: iCloud)
        alex.account.home?.failure = { _ in .storageFull }
        await #expect(throws: CloudSyncError.storageFull) { try await sam.openInvitation(from: alex) }
        #expect(sam.service.status == .joined)

        alex.account.home?.failure = { _ in nil }
        try await sam.leave()
        #expect(sam.service.status == .notShared)
        #expect(try sam.titles.isEmpty)
        #expect(sam.service.lastSyncErrorMessage == nil)
    }

    @Test("When someone stops sharing, everyone keeps the chores")
    func stopSharing() async throws {
        let (alex, sam) = try await couple()
        try sam.addChore("Vacuum")
        try await sam.sync()
        try await alex.stopSharing()
        #expect(alex.service.status == .notShared)
        #expect(alex.account.home == nil)
        #expect(try alex.titles == ["Dishes", "Laundry", "Vacuum"])

        await #expect(throws: CloudSyncError.homeGone) { try await sam.sync() }
        #expect(sam.service.status == .notShared)
        #expect(sam.service.lastSyncErrorMessage == CloudSyncError.homeGone.localizedDescription)
        #expect(try sam.titles == ["Dishes", "Laundry", "Vacuum"])
    }

    @Test("A home stays shared when iCloud can't be reached to stop it")
    func stopSharingOffline() async throws {
        let (alex, _) = try await couple()
        alex.account.isOffline = true
        await #expect(throws: CloudSyncError.offline) { try await alex.stopSharing() }
        #expect(alex.service.status == .sharing)
    }

    @Test("Full storage doesn't keep anyone from stopping to share")
    func stopSharingWithFullStorage() async throws {
        let (alex, _) = try await couple()
        try alex.addChore("Vacuum")
        alex.account.home?.failure = { if case .save = $0 { .storageFull } else { nil } }
        try await alex.stopSharing()
        #expect(alex.service.status == .notShared)
        #expect(alex.account.home == nil)
    }

    @Test("Sharing again after stopping makes a fresh home that others can join")
    func shareAgain() async throws {
        let (alex, sam) = try await couple()
        try await alex.stopSharing()
        try await alex.invite()
        await #expect(throws: CloudSyncError.homeGone) { try await sam.sync() }
        try await sam.openInvitation(from: alex)
        try sam.addChore("Vacuum")
        try await sam.sync()
        try await alex.sync()
        #expect(try alex.titles == ["Dishes", "Laundry", "Vacuum"])
    }

    @Test("Starting over on one iPhone never empties the home of the others", arguments: [true, false])
    func startOver(isGuest: Bool) async throws {
        let (alex, sam) = try await couple()
        let (leaving, staying) = isGuest ? (sam, alex) : (alex, sam)
        try leaving.startOver()
        try await leaving.sync()
        #expect(leaving.service.status == .notShared)
        #expect(try leaving.titles.isEmpty)
        try? await staying.sync()
        #expect(try staying.titles == ["Dishes", "Laundry"])
    }

    @Test("A new home doesn't mix with the one that was there before starting over")
    func shareAfterStartingOver() async throws {
        let (alex, _) = try await couple()
        alex.account.isOffline = true
        try alex.startOver()
        await #expect(throws: CloudSyncError.offline) { try await alex.sync() }
        try alex.phone.setUp(chores: ["Mow the lawn"], people: ["Alex"])
        alex.account.isOffline = false

        try await alex.invite()
        #expect(try alex.titles == ["Mow the lawn"])
        #expect(alex.account.home?.names(of: .chore).count == 1)
    }

    @Test("Starting over stops a sync that's going on")
    func startOverDuringSync() async throws {
        let (_, sam) = try await couple()
        try sam.addChore("Vacuum")
        var isFirst = true
        iCloud.homes["alex"]?.whileSaving = {
            guard isFirst else { return }
            isFirst = false
            try sam.startOver()
        }
        await #expect(throws: CancellationError.self) { try await sam.sync() }
        #expect(sam.service.lastSyncErrorMessage == nil)
        #expect(sam.service.lastSyncedAt == nil)
        #expect(!FileManager.default.fileExists(atPath: sam.phone.ledgerFile.url.path))
        try await eventually { iCloud.guests["alex"] == [] }
        #expect(try sam.titles.isEmpty)
    }

    @Test("A dead invitation from version 1 isn't handed out")
    func invitationTakenBack() async throws {
        let alex = try SharingPhone("alex", in: iCloud)
        try alex.phone.setUp(chores: ["Dishes"])
        alex.phone.preferences.homeLink = HomeLink(url: FakeAccount.url(of: "alex"))
        #expect(alex.service.status == .sharing)
        await alex.service.refreshPeople()
        #expect(alex.service.status == .notShared)
    }

    @Test("The list of people stays when iCloud doesn't answer")
    func people() async throws {
        let (alex, sam) = try await couple()
        await alex.service.refreshPeople()
        #expect(alex.service.people.map(\.id) == ["alex", "sam"])
        #expect(alex.service.people.filter(\.isYou).map(\.id) == ["alex"])

        alex.account.isOffline = true
        await alex.service.refreshPeople()
        #expect(alex.service.people.count == 2)

        try await sam.leave()
        #expect(sam.service.people.isEmpty)
    }

    /// Alex shares a home with two chores, and Sam joined it.
    private func couple() async throws -> (alex: SharingPhone, sam: SharingPhone) {
        let alex = try SharingPhone("alex", in: iCloud)
        try alex.phone.setUp(chores: ["Dishes", "Laundry"])
        try await alex.invite()
        let sam = try SharingPhone("sam", in: iCloud)
        try await sam.openInvitation(from: alex)
        return (alex, sam)
    }
}
