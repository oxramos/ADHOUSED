import CloudKit
import Foundation
import SwiftData

/// Inviting people, joining and leaving.
extension HouseholdCloudSyncService {
    // MARK: - For the sharing screen

    /// Asks iCloud whether this account can be used, which tells signed out from restricted. Call it when the sharing
    /// screen appears and when the app comes back from Settings.
    public func checkAvailability() async {
        guard let cloud else { return }
        obstacle = await cloud.obstacle()
    }

    /// Loads who was invited and who joined. When iCloud doesn't answer, the list stays as it is.
    public func refreshPeople() async {
        guard let cloud, let home = preferences.homeLink,
              let found = try? await cloud.people(in: home),
              preferences.homeLink?.zoneID == home.zoneID else { return }
        if home.isOwn, found.isEmpty {
            // The invitation was taken back in version 1 or on another iPhone, so its link leads nowhere.
            cancelSyncs()
            unlink()
        } else {
            people = found
        }
    }

    // MARK: - Inviting

    /// Puts the home into iCloud, unless it's there already, and returns the invitation to it.
    ///
    /// Everything that gets shared comes from the database, whatever `tasks` and `members` say.
    public func prepareHouseholdCloudShare(
        for household: Household,
        tasks: [ChoreTask],
        members: [HouseholdMember]
    ) async throws -> (share: CKShare, container: CKContainer) {
        guard let context = household.modelContext else { throw CloudSyncError.databaseUnavailable }
        let invitation = try await shareHome(in: context)
        return (invitation.share, CKContainer(identifier: SharedAppGroup.iCloudContainerID))
    }

    func shareHome(in context: ModelContext) async throws -> HomeInvitation {
        guard let cloud else { throw CloudSyncError.unavailable(.notInThisBuild) }
        await checkAvailability()
        if let obstacle { throw CloudSyncError.unavailable(obstacle) }

        return try await queue.add { [self] in
            let context = try openDatabase(context)
            if let home = preferences.homeLink {
                let invitation = try await cloud.invitation(to: home, title: title(in: context))
                preferences.homeLink = HomeLink(ownerName: home.ownerName, url: invitation.url)
                return invitation
            }
            if homesToLeave.contains(.own) { try await leaveForGood(.own, cloud: cloud) }
            if let home = try await cloud.ownHome() {
                // Shared from another iPhone of the same person.
                try link(to: home)
            } else {
                // If this doesn't get to the end, the next sync clears away what's in iCloud by then.
                homesToLeave.add(.own)
                ledgerFile.delete()
                try await cloud.makeRoom()
            }
            // The invitation comes last, so nobody can open it and find an empty home.
            try await exchange(with: .own, in: context)
            let invitation = try await cloud.invitation(to: .own, title: title(in: context))
            homesToLeave.remove(.own)
            preferences.homeLink = HomeLink(url: invitation.url)
            return invitation
        }.value
    }

    /// People see the home's name before they accept an invitation.
    private func title(in context: ModelContext) throws -> String {
        try TaskActionService.home(in: context)?.name ?? "Our home"
    }

    // MARK: - Joining

    /// Joins the home that an invitation leads to. The chores that are on this iPhone already come along.
    public func acceptShareInvitation(metadata: CKShare.Metadata, in context: ModelContext) async throws {
        try await join(HomeLink(metadata), in: context) { cloud in try await cloud.accept(metadata) }
    }

    func join(
        _ home: HomeLink,
        in context: ModelContext,
        accept: @escaping @MainActor (any HomeCloud) async throws -> Void
    ) async throws {
        guard let cloud else { throw note(CloudSyncError.unavailable(.notInThisBuild), in: context) }
        // Whoever opens an invitation again shouldn't see why the last try failed while this one is running.
        lastSyncErrorMessage = nil
        cancelSyncs()
        try await queue.add { [self] in
            do {
                let context = try openDatabase(context)
                if home.isOwn {
                    // Someone opened their own invitation, for example on their second iPhone.
                    if preferences.homeLink?.isOwn != true { try link(to: home) }
                } else {
                    try await move(to: home, cloud: cloud, accept: accept)
                }
                homesToLeave.remove(home)
                if let home = preferences.homeLink { try await exchange(with: home, in: context) }
                await leaveUnwantedHomes()
            } catch {
                throw note(error, in: context)
            }
        }.value
    }

    /// Accepts the invitation and makes `home` the one this iPhone shares.
    private func move(
        to home: HomeLink,
        cloud: any HomeCloud,
        accept: (any HomeCloud) async throws -> Void
    ) async throws {
        let current = preferences.homeLink
        var guests: [SharedHomePerson] = []
        if let current, current.isOwn {
            guests = try await cloud.people(in: current).filter { !$0.isYou && $0.hasJoined }
        }
        // Two people invited each other and the other one was faster. They're both in this home now, and moving would
        // only pull them apart.
        if guests.contains(where: { $0.id == home.ownerName }) { return }

        // If the answer gets lost, the next sync should look whether it worked.
        hasLookedForHome = false
        do {
            try await accept(cloud)
        } catch CloudSyncError.homeGone, CloudSyncError.recordMissing {
            throw CloudSyncError.invitationGone
        }
        if current?.zoneID == home.zoneID {
            if let url = home.url { preferences.homeLink?.url = url }
            return
        }
        try link(to: home)
        // Whoever joined this person's own home keeps it.
        if let current, guests.isEmpty { homesToLeave.add(current) }
    }

    /// Finds the home this person joined, or shares, from another iPhone or before they got this one.
    func lookForHome() async throws {
        guard let cloud, !hasLookedForHome || !preferences.hasCompletedOnboarding else { return }
        var home = try await cloud.joinedHomes().first { !homesToLeave.contains($0) }
        if home == nil, !preferences.hasCompletedOnboarding, !homesToLeave.contains(.own) {
            home = try await cloud.ownHome()
        }
        hasLookedForHome = true
        // Someone who set up a new home in the meantime meant that one.
        guard let home, !home.isOwn || !preferences.hasCompletedOnboarding else { return }
        try link(to: home)
    }

    // MARK: - Leaving

    /// Stops sharing the home this person owns and removes it from iCloud. Everyone keeps the copy on their iPhone.
    public func stopSharing(in context: ModelContext) async throws {
        guard let cloud else { throw CloudSyncError.unavailable(.notInThisBuild) }
        cancelSyncs()
        try await queue.add { [self] in
            guard let home = preferences.homeLink, home.isOwn else { return }
            do {
                // One last time, so this copy has what the others did.
                try await exchange(with: home, in: openDatabase(context))
            } catch let error as CloudSyncError where !error.isTemporary {
                // Trying again wouldn't help, and that's no reason to go on sharing.
            }
            try await cloud.leave(home)
            unlink()
            lastSyncErrorMessage = nil
        }.value
    }

    /// Leaves a home shared by someone else. The copy on this iPhone stays, but no longer follows the others.
    ///
    /// Works without a connection too. iCloud hears about it as soon as there is one.
    public func leaveSharedHome(in context: ModelContext) async throws {
        guard let home = preferences.homeLink else { return }
        guard !home.isOwn else { return try await stopSharing(in: context) }
        cancelSyncs()
        try await queue.add { [self] in
            let context = try openDatabase(context)
            // One last time, so the others have what was done here. Unless their home never got here, because then
            // whoever leaves doesn't want it.
            let ledger = ledgerFile.load(zoneID: home.zoneID, homeID: try TaskActionService.home(in: context)?.id)
            if ledger?.isJoining != true { try? await exchange(with: home, in: context) }
            homesToLeave.add(home)
            unlink()
            lastSyncErrorMessage = nil
            await leaveUnwantedHomes()
        }.value
    }

    /// Ends this iPhone's part in a shared home right away. For starting over, when nothing here may reach the others
    /// anymore.
    func forgetSharedHome() {
        cancelSyncs()
        lastSyncErrorMessage = nil
        guard let home = preferences.homeLink else { return }
        homesToLeave.add(home)
        unlink()
        queue.add { [self] in await leaveUnwantedHomes() }
    }

    /// Leaves the homes that iCloud hasn't been told about yet. Whatever doesn't work now is left for the next sync.
    func leaveUnwantedHomes() async {
        guard let cloud else { return }
        for home in homesToLeave.all where home.zoneID != preferences.homeLink?.zoneID {
            try? await leaveForGood(home, cloud: cloud)
        }
    }

    /// Leaves a home and makes sure that it's really gone, because iCloud may go on listing it for a moment. A home
    /// that only seemed to be gone would come back to this iPhone.
    private func leaveForGood(_ home: HomeLink, cloud: any HomeCloud) async throws {
        try await cloud.leave(home)
        let isStillThere = home.isOwn
            ? try await cloud.ownHome() != nil
            : try await cloud.joinedHomes().contains { $0.ownerName == home.ownerName }
        if isStillThere { throw CloudSyncError.busy(retryAfter: nil) }
        homesToLeave.remove(home)
    }
}
