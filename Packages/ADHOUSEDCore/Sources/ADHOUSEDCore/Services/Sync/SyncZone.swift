import Foundation

/// The part of iCloud that holds one home. `CloudKitZone` is the real one, and tests use one in memory.
protocol SyncZone: Sendable {
    /// One page of what changed since `token`, or of everything when there is no token.
    /// Throws if anything in the page can't be read, so a gap is never mistaken for a deletion.
    func changes(since token: Data?) async throws -> CloudChanges

    /// Saves records whose version in iCloud is still the one they were based on, and tells how each one went.
    func save(_ records: [CloudSave]) async throws -> [String: Result<CloudStamp, CloudSyncError>]

    func delete(_ names: [String]) async throws
}

/// A record as iCloud has it.
struct CloudRecord: Sendable {
    let name: String
    let kind: String
    var values: [String: SyncValue]
    var stamp: CloudStamp
}

/// What iCloud knows about a saved version of a record.
struct CloudStamp: Codable, Hashable, Sendable {
    /// The record as iCloud returned it. A change is based on it, so iCloud can refuse the change when someone else
    /// was faster, and values that this app version doesn't know stay as they are.
    var original: Data
    var savedAt: Date?
    var createdAt: Date?
}

struct CloudChanges: Sendable {
    var records: [CloudRecord] = []
    var deletedNames: [String] = []
    var token: Data
    var hasMore = false
}

struct CloudSave: Sendable {
    let name: String
    let kind: String
    var values: [String: SyncValue]
    /// Values that are empty now, so iCloud should forget what it has.
    var emptied: [String] = []
    /// The version the change is based on, or `nil` for a record iCloud doesn't have yet.
    var original: Data?
}
