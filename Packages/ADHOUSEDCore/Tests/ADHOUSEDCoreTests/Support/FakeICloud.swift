import CloudKit
import Foundation
@testable import ADHOUSEDCore

/// iCloud in memory, with the homes of several people in it.
@MainActor
final class FakeICloud {
    /// The homes by the account that owns them.
    fileprivate(set) var homes: [String: FakeCloud] = [:]
    /// Who joined, by the account that owns the home. A home without an entry has no invitation.
    fileprivate(set) var guests: [String: Set<String>] = [:]
}

/// iCloud as one person sees it.
@MainActor
final class FakeAccount: HomeCloud {
    let name: String
    private let iCloud: FakeICloud

    var problem: SharingObstacle?
    var isOffline = false
    /// Makes one kind of request fail.
    var failure: (Request) -> CloudSyncError? = { _ in nil }
    /// Goes on listing homes for a while after this person left them.
    var listsLeftHomes = false
    private(set) var subscriptions: [HomeLink] = []
    private var leftHomes: Set<String> = []

    enum Request {
        case look, makeRoom, invite, join, people, leave
    }

    init(_ name: String, in iCloud: FakeICloud) {
        self.name = name
        self.iCloud = iCloud
    }

    /// This person's own home, once it's in iCloud.
    var home: FakeCloud? { iCloud.homes[name] }

    // MARK: HomeCloud

    func obstacle() async -> SharingObstacle? { problem }

    func zone(of home: HomeLink) -> any SyncZone {
        VisibleHome(owner: home.ownerName ?? name, account: self)
    }

    func joinedHomes() async throws -> [HomeLink] {
        try send(.look)
        let joined = iCloud.guests.filter { $0.value.contains(name) }.map(\.key)
        return (listsLeftHomes ? joined + leftHomes : joined).sorted().map { HomeLink(ownerName: $0) }
    }

    func ownHome() async throws -> HomeLink? {
        try send(.look)
        return iCloud.guests[name] == nil ? nil : HomeLink(url: Self.url(of: name))
    }

    func makeRoom() async throws {
        try send(.makeRoom)
        if iCloud.homes[name] == nil { iCloud.homes[name] = FakeCloud() }
    }

    func invitation(to home: HomeLink, title: String) async throws -> HomeInvitation {
        try send(.invite)
        let owner = home.ownerName ?? name
        if home.isOwn, iCloud.homes[owner] != nil { iCloud.guests[owner] = iCloud.guests[owner] ?? [] }
        guard iCloud.guests[owner] != nil else { throw CloudSyncError.homeGone }
        let zoneID = CKRecordZone.ID(zoneName: HouseholdCloudSyncService.zoneName, ownerName: CKCurrentUserDefaultName)
        let root = CKRecord(recordType: "Household", recordID: CKRecord.ID(recordName: "Household-Primary", zoneID: zoneID))
        return HomeInvitation(url: Self.url(of: owner), share: CKShare(rootRecord: root))
    }

    /// Tests call `join(homeOf:)` instead, because only iCloud can make the metadata of a real invitation.
    func accept(_ invitation: CKShare.Metadata) async throws {
        try send(.join)
    }

    func people(in home: HomeLink) async throws -> [SharedHomePerson] {
        try send(.people)
        let owner = home.ownerName ?? name
        guard let guests = iCloud.guests[owner] else { return [] }
        return ([owner] + guests.sorted()).map {
            SharedHomePerson(id: $0, name: $0, isYou: $0 == name, isOwner: $0 == owner, hasJoined: true)
        }
    }

    func subscribe(to home: HomeLink) async throws {
        subscriptions.append(home)
    }

    func leave(_ home: HomeLink) async throws {
        try send(.leave)
        if let owner = home.ownerName {
            iCloud.guests[owner]?.remove(name)
            leftHomes.insert(owner)
        } else {
            iCloud.homes[name] = nil
            iCloud.guests[name] = nil
        }
    }

    // MARK: Pieces

    func join(homeOf owner: String) throws {
        try send(.join)
        guard iCloud.guests[owner] != nil else { throw CloudSyncError.recordMissing }
        iCloud.guests[owner]?.insert(name)
    }

    static func url(of owner: String) -> URL {
        URL(string: "https://www.icloud.com/share/\(owner)") ?? URL(fileURLWithPath: "/")
    }

    fileprivate func records(of owner: String) throws -> FakeCloud {
        if isOffline { throw CloudSyncError.offline }
        guard let home = iCloud.homes[owner],
              owner == name || iCloud.guests[owner]?.contains(name) == true else { throw CloudSyncError.homeGone }
        return home
    }

    private func send(_ request: Request) throws {
        if isOffline { throw CloudSyncError.offline }
        if let error = failure(request) { throw error }
    }
}

/// The records of a home for as long as someone may see them.
@MainActor
private final class VisibleHome: SyncZone {
    let owner: String
    let account: FakeAccount

    init(owner: String, account: FakeAccount) {
        self.owner = owner
        self.account = account
    }

    func changes(since token: Data?) async throws -> CloudChanges {
        try await account.records(of: owner).changes(since: token)
    }

    func save(_ records: [CloudSave]) async throws -> [String: Result<CloudStamp, CloudSyncError>] {
        try await account.records(of: owner).save(records)
    }

    func delete(_ names: [String]) async throws {
        try await account.records(of: owner).delete(names)
    }
}
