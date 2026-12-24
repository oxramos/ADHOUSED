import CloudKit
import Foundation

/// A home in iCloud: one record zone in the database of the person who shared it.
struct CloudKitZone: SyncZone {
    let database: CKDatabase
    let zoneID: CKRecordZone.ID

    func changes(since token: Data?) async throws -> CloudChanges {
        let start = try token.map(Self.changeToken)
        return try await database.asking { [zoneID] database in
            let page = try await database.recordZoneChanges(inZoneWith: zoneID, since: start)
            return CloudChanges(
                records: try page.modificationResultsByID.values.map { try CloudRecord($0.get().record) },
                deletedNames: page.deletions.map(\.recordID.recordName),
                token: try page.changeToken.archived(),
                hasMore: page.moreComing
            )
        }
    }

    func save(_ saves: [CloudSave]) async throws -> [String: Result<CloudStamp, CloudSyncError>] {
        let records = saves.compactMap { $0.record(in: zoneID) }
        guard !records.isEmpty else { return saves.answers(.failure(.recordMissing)) }
        let answers = try await database.asking { database in
            try await database.modifyRecords(
                saving: records, deleting: [], savePolicy: .ifServerRecordUnchanged, atomically: false
            ).saveResults
        }
        // A record that couldn't be made from what the ledger kept has to be read again.
        var results = saves.answers(.failure(.recordMissing))
        for record in records { results[record.recordID.recordName] = .failure(.busy(retryAfter: nil)) }
        for (id, answer) in answers { results[id.recordName] = try Self.result(of: answer) }
        return results
    }

    func delete(_ names: [String]) async throws {
        let ids = names.map { CKRecord.ID(recordName: $0, zoneID: zoneID) }
        try await database.asking { database in
            let answers = try await database.modifyRecords(saving: [], deleting: ids, atomically: false).deleteResults
            for case .failure(let error) in answers.values where (error as? CKError)?.code != .unknownItem { throw error }
        }
    }

    private static func result(of answer: Result<CKRecord, any Error>) throws -> Result<CloudStamp, CloudSyncError> {
        do {
            return .success(try CloudStamp(answer.get()))
        } catch {
            let error = CloudSyncError.translating(error)
            guard let reason = error as? CloudSyncError else { throw error }
            return .failure(reason)
        }
    }

    private static func changeToken(_ data: Data) throws -> CKServerChangeToken {
        guard let token = try? NSKeyedUnarchiver.unarchivedObject(ofClass: CKServerChangeToken.self, from: data) else {
            throw CloudSyncError.tokenExpired
        }
        return token
    }
}

extension CKDatabase {
    /// Sends a request that someone may be waiting for, and puts what goes wrong into plain words.
    func asking<Answer>(_ request: @Sendable (CKDatabase) async throws -> Answer) async throws -> Answer {
        let configuration = CKOperation.Configuration()
        configuration.qualityOfService = .userInitiated
        // CloudKit would otherwise keep trying for up to a week.
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 60
        do {
            return try await configuredWith(configuration: configuration, body: request)
        } catch {
            throw CloudSyncError.translating(error)
        }
    }
}

// MARK: - Records

extension CloudRecord {
    init(_ record: CKRecord) throws {
        name = record.recordID.recordName
        kind = record.recordType
        values = record.allKeys().reduce(into: [:]) { values, key in
            values[key] = record.object(forKey: key).flatMap(SyncValue.init(cloudValue:))
        }
        stamp = try CloudStamp(record)
    }
}

extension CloudStamp {
    init(_ record: CKRecord) throws {
        original = try record.archived()
        savedAt = record.modificationDate
        createdAt = record.creationDate
    }
}

extension CloudSave {
    /// The record to send, or `nil` when the version it's based on can't be read anymore.
    func record(in zoneID: CKRecordZone.ID) -> CKRecord? {
        let record: CKRecord
        if let original {
            guard let known = try? NSKeyedUnarchiver.unarchivedObject(ofClass: CKRecord.self, from: original) else { return nil }
            record = known
        } else {
            record = CKRecord(recordType: kind, recordID: CKRecord.ID(recordName: name, zoneID: zoneID))
        }
        for (name, value) in values { record.setObject(value.cloudValue, forKey: name) }
        for name in emptied { record.setObject(nil, forKey: name) }
        // People see everything that belongs to the home they joined, and nothing else.
        if name != CloudKind.homeName, record.parent == nil {
            record.setParent(CKRecord.ID(recordName: CloudKind.homeName, zoneID: zoneID))
        }
        return record
    }
}

private extension [CloudSave] {
    // Inside an array, `Result` alone means something else.
    func answers(_ answer: Swift.Result<CloudStamp, CloudSyncError>) -> [String: Swift.Result<CloudStamp, CloudSyncError>] {
        reduce(into: [:]) { answers, save in answers[save.name] = answer }
    }
}

private extension SyncValue {
    /// `nil` for kinds of values that this app version doesn't use.
    init?(cloudValue: any CKRecordValue) {
        switch cloudValue {
        case let text as String: self = .text(text)
        case let number as Int: self = .number(number)
        case let date as Date: self = SyncValue(date)
        case let data as Data: self = .data(data)
        default: return nil
        }
    }

    var cloudValue: any CKRecordValue {
        switch self {
        case .text(let text): text as CKRecordValue
        case .number(let number): number as CKRecordValue
        case .date(let milliseconds): Date(timeIntervalSince1970: Double(milliseconds) / 1000) as CKRecordValue
        case .data(let data): data as CKRecordValue
        }
    }
}

private extension NSSecureCoding {
    func archived() throws -> Data {
        try NSKeyedArchiver.archivedData(withRootObject: self, requiringSecureCoding: true)
    }
}
