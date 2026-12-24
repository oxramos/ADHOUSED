import CloudKit
import Foundation

/// The shared homes in iCloud. `CloudKitHomes` is the real one, and tests use one in memory.
@MainActor
protocol HomeCloud {
    /// Why iCloud can't be used right now, or `nil` when it can.
    func obstacle() async -> SharingObstacle?

    /// The records of a home.
    func zone(of home: HomeLink) -> any SyncZone

    /// The homes of others that this person joined, on whatever device.
    func joinedHomes() async throws -> [HomeLink]

    /// The home this person shares, or `nil` when they don't share one.
    func ownHome() async throws -> HomeLink?

    /// Makes room for a home in this person's iCloud. Does nothing when there is some already.
    func makeRoom() async throws

    /// The invitation to a home. This person's own home gets one the first time.
    func invitation(to home: HomeLink, title: String) async throws -> HomeInvitation

    /// Accepts an invitation that someone opened.
    func accept(_ invitation: CKShare.Metadata) async throws

    /// Everyone who was invited, starting with the owner. Empty when the home isn't shared.
    func people(in home: HomeLink) async throws -> [SharedHomePerson]

    /// Asks iCloud to wake this iPhone when someone changes something.
    func subscribe(to home: HomeLink) async throws

    /// Takes this person out of someone else's home, or removes their own home from iCloud for everyone.
    /// Works when that already happened, too.
    func leave(_ home: HomeLink) async throws
}

struct HomeInvitation: Sendable {
    let url: URL
    let share: CKShare
}
