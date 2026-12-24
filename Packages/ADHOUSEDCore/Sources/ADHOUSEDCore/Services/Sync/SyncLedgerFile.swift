import Foundation

/// Reads and writes the ledger next to the database, because one is useless without the other.
struct SyncLedgerFile {
    static let name = "SyncLedger.plist"
    var url = SharedAppGroup.storeDirectory.appendingPathComponent(Self.name)

    /// `nil` when there is none, when it can't be read, or when it's about another home. The next sync then compares
    /// everything from scratch, which is slower but never loses anything.
    func load(zoneID: String, homeID: UUID?) -> SyncLedger? {
        guard let data = try? Data(contentsOf: url),
              let ledger = try? PropertyListDecoder().decode(SyncLedger.self, from: data),
              ledger.zoneID == zoneID,
              ledger.homeID == nil || ledger.homeID == homeID else { return nil }
        return ledger
    }

    func save(_ ledger: SyncLedger) throws {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        try encoder.encode(ledger).write(to: url, options: .atomic)
    }

    func delete() {
        try? FileManager.default.removeItem(at: url)
    }
}
