import CloudKit
import Foundation

/// The shared homes in the real iCloud.
struct CloudKitHomes: HomeCloud {
    private let container: CKContainer

    /// `nil` in the simulator, in tests and in builds signed without iCloud, because CloudKit would stop the app there.
    init?() {
        let isEnabled = Bundle.main.object(forInfoDictionaryKey: "ADHOUSEDCloudKitContainerEnabled") as? Bool
        guard isEnabled == true else { return nil }
        container = CKContainer(identifier: SharedAppGroup.iCloudContainerID)
    }

    func obstacle() async -> SharingObstacle? {
        switch try? await container.accountStatus() {
        case .available: nil
        case .noAccount: .signedOut
        case .restricted: .restricted
        default: .temporarilyUnavailable
        }
    }

    func zone(of home: HomeLink) -> any SyncZone {
        CloudKitZone(database: database(of: home), zoneID: home.recordZoneID)
    }

    // MARK: Finding homes

    func joinedHomes() async throws -> [HomeLink] {
        try await container.sharedCloudDatabase.asking { database in
            try await database.allRecordZones()
                .map(\.zoneID)
                .filter { $0.zoneName == HouseholdCloudSyncService.zoneName }
                .map { HomeLink(ownerName: $0.ownerName) }
        }
    }

    func ownHome() async throws -> HomeLink? {
        try await share(of: .own)?.url.map { HomeLink(url: $0) }
    }

    // MARK: Sharing

    func makeRoom() async throws {
        let zone = CKRecordZone(zoneID: HomeLink.own.recordZoneID)
        try await container.privateCloudDatabase.asking { database in
            let answers = try await database.modifyRecordZones(saving: [zone], deleting: []).saveResults
            for answer in answers.values { _ = try answer.get() }
        }
    }

    func invitation(to home: HomeLink, title: String) async throws -> HomeInvitation {
        var share = try await share(of: home)
        if share == nil, home.isOwn { share = try await makeShare(title: title) }
        guard let share, let url = share.url else { throw CloudSyncError.homeGone }
        return HomeInvitation(url: url, share: share)
    }

    func accept(_ invitation: CKShare.Metadata) async throws {
        guard invitation.participantStatus != .accepted else { return }
        do {
            _ = try await container.accept(invitation)
        } catch {
            throw CloudSyncError.translating(error)
        }
    }

    func people(in home: HomeLink) async throws -> [SharedHomePerson] {
        guard let share = try await share(of: home) else { return [] }
        let you = share.currentUserParticipant
        let people = share.participants
            .filter { $0.acceptanceStatus != .removed }
            .map { SharedHomePerson($0, isYou: $0 == you) }
        return people.filter(\.isOwner) + people.filter { !$0.isOwner }
    }

    func subscribe(to home: HomeLink) async throws {
        let subscription = CKDatabaseSubscription(
            subscriptionID: home.isOwn ? "adhoused-private-changes" : "adhoused-shared-changes"
        )
        let notification = CKSubscription.NotificationInfo()
        notification.shouldSendContentAvailable = true
        subscription.notificationInfo = notification
        try await database(of: home).asking { database in
            let answers = try await database.modifySubscriptions(saving: [subscription], deleting: []).saveResults
            for answer in answers.values { _ = try answer.get() }
        }
    }

    // MARK: Leaving

    func leave(_ home: HomeLink) async throws {
        do {
            if home.isOwn {
                try await removeOwnHome()
            } else {
                try await leaveShare(of: home)
            }
        } catch CloudSyncError.homeGone, CloudSyncError.recordMissing {
            // Gone already, which is what was asked for.
        }
    }

    private func removeOwnHome() async throws {
        try await container.privateCloudDatabase.asking { database in
            let answers = try await database.modifyRecordZones(saving: [], deleting: [HomeLink.own.recordZoneID]).deleteResults
            for answer in answers.values { try answer.get() }
        }
    }

    /// When someone who joined deletes the share, iCloud only takes out that person. It goes on for everyone else.
    private func leaveShare(of home: HomeLink) async throws {
        guard let shareID = try await share(of: home)?.recordID else { return }
        try await database(of: home).asking { database in
            let answers = try await database.modifyRecords(saving: [], deleting: [shareID]).deleteResults
            for answer in answers.values { try answer.get() }
        }
    }

    // MARK: Pieces

    private func database(of home: HomeLink) -> CKDatabase {
        home.isOwn ? container.privateCloudDatabase : container.sharedCloudDatabase
    }

    /// The share that lets others see the home, or `nil` when there is none.
    private func share(of home: HomeLink) async throws -> CKShare? {
        do {
            return try await database(of: home).asking { database in
                let record = try await database.record(for: home.recordID)
                guard let shareID = record.share?.recordID else { return nil }
                return try await database.record(for: shareID) as? CKShare
            }
        } catch CloudSyncError.homeGone, CloudSyncError.recordMissing {
            return nil
        }
    }

    /// The home has to be in iCloud already.
    private func makeShare(title: String) async throws -> CKShare? {
        try await container.privateCloudDatabase.asking { database in
            let home = try await database.record(for: HomeLink.own.recordID)
            let share = CKShare(rootRecord: home)
            share[CKShare.SystemFieldKey.title] = title as CKRecordValue
            share.publicPermission = .readWrite
            let answers = try await database.modifyRecords(saving: [home, share], deleting: []).saveResults
            return try answers.values.map { try $0.get() }.compactMap { $0 as? CKShare }.first
        }
    }
}

extension HomeLink {
    /// The home that an invitation leads to.
    init(_ invitation: CKShare.Metadata) {
        let zoneID = invitation.hierarchicalRootRecordID?.zoneID ?? invitation.share.recordID.zoneID
        let isOwn = invitation.participantRole == .owner || zoneID.ownerName == CKCurrentUserDefaultName
        self.init(ownerName: isOwn ? nil : zoneID.ownerName, url: invitation.share.url)
    }

    fileprivate var recordZoneID: CKRecordZone.ID {
        CKRecordZone.ID(zoneName: HouseholdCloudSyncService.zoneName, ownerName: ownerName ?? CKCurrentUserDefaultName)
    }

    fileprivate var recordID: CKRecord.ID {
        CKRecord.ID(recordName: CloudKind.homeName, zoneID: recordZoneID)
    }
}

private extension SharedHomePerson {
    init(_ participant: CKShare.Participant, isYou: Bool) {
        let identity = participant.userIdentity
        let names = [
            identity.nameComponents?.formatted(), identity.lookupInfo?.emailAddress, identity.lookupInfo?.phoneNumber
        ]
        self.init(
            id: identity.userRecordID?.recordName ?? participant.participantID,
            name: names.compactMap { $0 }.first { !$0.isEmpty },
            isYou: isYou,
            isOwner: participant.role == .owner,
            hasJoined: participant.acceptanceStatus == .accepted
        )
    }
}
