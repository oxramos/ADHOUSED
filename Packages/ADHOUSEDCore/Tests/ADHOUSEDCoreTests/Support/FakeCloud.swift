import Foundation
@testable import ADHOUSEDCore

/// An iCloud zone in memory. It hands out changes in pages and refuses changes based on an old version, like the
/// real one, and it can fail on demand.
@MainActor
final class FakeCloud: SyncZone {
    enum Request {
        case read(page: Int)
        case save([CloudSave])
        case delete
    }

    private struct Stored {
        var record: CloudRecord
        var version: Int
    }

    var pageSize = 100
    /// The clock that stamps saved records.
    var now = TestTime.noon
    /// Makes a request fail before anything happens.
    var failure: (Request) -> CloudSyncError? = { _ in nil }
    /// Refuses single records of a save.
    var refusal: (CloudSave) -> CloudSyncError? = { _ in nil }
    /// Run while a request is on its way, before iCloud looks at it.
    var whileReading: () async throws -> Void = {}
    var whileSaving: () async throws -> Void = {}
    /// Saves the next batch, but all the iPhone hears is this error.
    var lostAnswer: CloudSyncError?
    /// Change tokens from before this one aren't valid anymore.
    var oldestToken = 0

    private(set) var savedNames: [String] = []
    private(set) var readCount = 0
    private var stored: [String: Stored] = [:]
    /// The number of the last change of every name, including deleted ones.
    private var lastChange: [String: Int] = [:]
    private var changeCount = 0

    // MARK: SyncZone

    func changes(since token: Data?) async throws -> CloudChanges {
        let start = token.flatMap { Int(String(decoding: $0, as: UTF8.self)) } ?? 0
        readCount += 1
        if let error = failure(.read(page: start / pageSize)) { throw error }
        try await whileReading()
        if token != nil, start < oldestToken { throw CloudSyncError.tokenExpired }

        let waiting = lastChange.filter { $0.value > start }.sorted { $0.value < $1.value }
        let page = waiting.prefix(pageSize)
        let hasMore = page.count < waiting.count
        let end = hasMore ? page.last?.value ?? changeCount : changeCount
        return CloudChanges(
            records: page.compactMap { stored[$0.key]?.record },
            deletedNames: page.map(\.key).filter { stored[$0] == nil },
            token: Data(String(end).utf8),
            hasMore: hasMore
        )
    }

    func save(_ records: [CloudSave]) async throws -> [String: Result<CloudStamp, CloudSyncError>] {
        if let error = failure(.save(records)) { throw error }
        try await whileSaving()
        var results: [String: Result<CloudStamp, CloudSyncError>] = [:]
        for save in records { results[save.name] = result(of: save) }
        if let error = lostAnswer {
            lostAnswer = nil
            throw error
        }
        return results
    }

    func delete(_ names: [String]) async throws {
        if let error = failure(.delete) { throw error }
        for name in names where stored[name] != nil {
            stored[name] = nil
            noteChange(of: name)
        }
    }

    // MARK: Looking inside

    var names: [String] { stored.keys.sorted() }

    subscript(name: String) -> CloudRecord? { stored[name]?.record }

    func names(of kind: CloudKind) -> [String] {
        names.filter { stored[$0]?.record.kind == kind.rawValue }
    }

    /// What version 1 does after it couldn't read iCloud: it sends its own copy, whatever iCloud has by now.
    func overwrite(_ name: String, kind: CloudKind, values: [String: SyncValue]) {
        store(values, name: name, kind: kind.rawValue)
    }

    // MARK: Pieces

    private func result(of save: CloudSave) -> Result<CloudStamp, CloudSyncError> {
        if let error = refusal(save) { return .failure(error) }
        if let original = save.original {
            guard let current = stored[save.name] else { return .failure(.recordMissing) }
            guard current.record.stamp.original == original else { return .failure(.recordChanged) }
        } else if stored[save.name] != nil {
            return .failure(.recordChanged)
        }
        savedNames.append(save.name)
        return .success(store(save.values, emptied: save.emptied, name: save.name, kind: save.kind))
    }

    @discardableResult
    private func store(
        _ values: [String: SyncValue],
        emptied: [String] = [],
        name: String,
        kind: String
    ) -> CloudStamp {
        let current = stored[name]
        let version = (current?.version ?? 0) + 1
        let stamp = CloudStamp(
            original: Data("\(name) version \(version)".utf8),
            savedAt: now,
            createdAt: current?.record.stamp.createdAt ?? now
        )
        var all = current?.record.values ?? [:]
        all.merge(values) { _, new in new }
        for name in emptied { all[name] = nil }
        stored[name] = Stored(
            record: CloudRecord(name: name, kind: kind, values: all, stamp: stamp),
            version: version
        )
        noteChange(of: name)
        return stamp
    }

    private func noteChange(of name: String) {
        changeCount += 1
        lastChange[name] = changeCount
    }
}
