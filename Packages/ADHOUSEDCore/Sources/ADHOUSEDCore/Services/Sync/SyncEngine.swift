import Foundation
import SwiftData
import os

/// Brings the home on this iPhone and the one in iCloud together: read what changed there, merge, then send what
/// changed here.
///
/// The order protects people's data. Nothing is compared until every page was read, nothing is sent until the merged
/// chores are saved here, and iCloud refuses a change to a record that someone else changed in the meantime.
@MainActor
struct SyncEngine {
    let zone: any SyncZone
    /// Whether the home lives in this person's iCloud, so this iPhone may put it there.
    let ownsHome: Bool
    let context: ModelContext
    var preferences: ADHOUSEDPreferences = .shared
    var removalLog = RemovalLog.current
    var ledgerFile = SyncLedgerFile()
    var now: () -> Date = { .now }
    var wait: (TimeInterval) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }
    /// Called as soon as changes from the others are saved on this iPhone, even if sending fails after that.
    var tookInChanges: () -> Void = {}

    private static let rounds = 3
    private static let batchSize = 200
    private static let log = Logger(subsystem: "ADHOUSED", category: "Sync")

    func run(from ledger: SyncLedger) async throws {
        var ledger = ledger
        for _ in 1...Self.rounds {
            let fetched = try await fetchChanges(since: ledger.token)
            let saves = try takeIn(fetched, ledger: &ledger)
            if try await send(saves, ledger: &ledger) {
                try await shareHistory(ledger: &ledger)
                return
            }
            // Someone else was faster with one of the records, so their version has to be merged first.
        }
        throw CloudSyncError.tooManyChanges
    }

    // MARK: Reading

    /// Reads every page before anything is compared. If one fails the sync ends here, because the chores on a missing
    /// page would look as if iCloud didn't have them.
    private func fetchChanges(since token: Data?) async throws -> FetchedChanges {
        var fetched = FetchedChanges(token: token, isComplete: token == nil)
        while true {
            let page: CloudChanges
            do {
                page = try await retrying { [token = fetched.token] in try await zone.changes(since: token) }
            } catch CloudSyncError.tokenExpired where token != nil {
                return try await fetchChanges(since: nil)
            }
            for record in page.records {
                fetched.records[record.name] = record
                fetched.deletedNames.remove(record.name)
            }
            for name in page.deletedNames {
                fetched.records[name] = nil
                fetched.deletedNames.insert(name)
            }
            fetched.token = page.token
            if !page.hasMore { return fetched }
        }
    }

    // MARK: Merging

    /// Merges what was read into the chores here and returns what iCloud should hear about.
    private func takeIn(_ fetched: FetchedChanges, ledger: inout SyncLedger) throws -> [PendingSave] {
        let now = now()
        // Chores make up for a break that ended before someone else's iPhone can take the break off the list.
        try TaskActionService.reconcileElapsedVacationBreaks(in: context, preferences: preferences, now: now)
        var pass = SyncPass(
            ledger: ledger,
            fetched: fetched,
            removals: removalLog.entries,
            ownsHome: ownsHome,
            context: context,
            preferences: preferences,
            now: now
        )
        try TaskActionService.save(in: context) { try pass.run() }
        if pass.changedThisPhone { tookInChanges() }
        // Only now does this iPhone really have what iCloud sent. Until then the next sync has to read it again.
        ledger = pass.ledger
        try ledgerFile.save(ledger)
        removalLog.forget(pass.cameBack)
        return pass.saves
    }

    // MARK: Sending

    /// Sends the home first because everything belongs to it, then people, then chores, so that no chore arrives
    /// before the person it's meant for. Returns false when someone else changed one of the records in the meantime.
    private func send(_ saves: [PendingSave], ledger: inout SyncLedger) async throws -> Bool {
        let records = Dictionary(saves.map { ($0.save.name, $0.record) }, uniquingKeysWith: { _, last in last })
        for kind in [CloudKind.home, .person, .chore] {
            var wasOvertaken = false
            var problem: CloudSyncError?
            let group = saves.map(\.save).filter { $0.kind == kind.rawValue }
            for save in group { ledger.unconfirmed[save.name] = records[save.name] }
            if !group.isEmpty { try ledgerFile.save(ledger) }

            try await save(group, ledger: &ledger) { save, result, ledger in
                switch result {
                case .success(let stamp):
                    guard var record = records[save.name] else { return }
                    if kind == .person { record.editedAt = stamp.savedAt ?? record.editedAt }
                    ledger.records[save.name] = SyncLedger.Entry(record: record, stamp: stamp)
                case .failure(.recordChanged):
                    wasOvertaken = true
                    // iCloud has it but never mentioned it, so the ledger can't be right.
                    if save.original == nil { ledger.token = nil }
                case .failure(.recordMissing):
                    wasOvertaken = true
                    ledger.token = nil
                case .failure(let error):
                    problem = problem ?? error
                }
            }
            if let problem { throw problem }
            if wasOvertaken { return false }
        }
        return true
    }

    /// Saves in batches and remembers after each one what arrived. A batch that iCloud finds too large is split.
    private func save(
        _ records: [CloudSave],
        ledger: inout SyncLedger,
        note: (CloudSave, Result<CloudStamp, CloudSyncError>, inout SyncLedger) -> Void
    ) async throws {
        var remaining = records[...]
        var size = Self.batchSize
        while !remaining.isEmpty {
            let batch = Array(remaining.prefix(size))
            var tries = 0
            do {
                let results = try await retrying {
                    tries += 1
                    return try await zone.save(batch)
                }
                for record in batch {
                    let result = results[record.name] ?? .failure(.busy(retryAfter: nil))
                    if isCertain(result, tries: tries) { ledger.unconfirmed[record.name] = nil }
                    note(record, result, &ledger)
                }
                try ledgerFile.save(ledger)
                remaining = remaining.dropFirst(batch.count)
            } catch CloudSyncError.tooLarge where batch.count > 1 {
                size = batch.count / 2
            }
        }
    }

    /// Whether an answer tells what happened to a record. After an earlier try without an answer, "someone else changed
    /// it" can also mean that the earlier try arrived.
    private func isCertain(_ result: Result<CloudStamp, CloudSyncError>, tries: Int) -> Bool {
        switch result {
        case .success: true
        case .failure(.busy): false
        case .failure: tries == 1
        }
    }

    /// Tries again when iCloud asks for a moment of patience. Stops when the home was left in the meantime, because
    /// then nothing may be written down about it anymore.
    private func retrying<Value>(_ work: () async throws -> Value) async throws -> Value {
        var attempt = 1
        while true {
            do {
                let value = try await work()
                try Task.checkCancellation()
                return value
            } catch CloudSyncError.busy(let delay) where attempt < 3 && (delay ?? 0) <= 10 {
                try await wait(delay ?? TimeInterval(2 * attempt))
                attempt += 1
            }
        }
    }

    // MARK: History

    /// Sends completions and deletions. They are kinds of records that iCloud's database has to be set up for, so when
    /// it refuses them they wait a day instead of keeping chores from syncing.
    private func shareHistory(ledger: inout SyncLedger) async throws {
        let now = now()
        if let pause = ledger.historyPausedUntil, pause > now { return }

        var refusal: CloudSyncError?
        do {
            try await save(unsentHistory(ledger: ledger, now: now), ledger: &ledger) { save, result, ledger in
                switch result {
                case .success, .failure(.recordChanged):
                    // Written once and never changed, so one that exists already is the same one.
                    ledger.noteHistory(name: save.name, kind: save.kind, values: save.values)
                case .failure(let error):
                    refusal = refusal ?? error
                }
            }
        } catch let error as CloudSyncError {
            refusal = error
        }
        switch refusal {
        case .failed, .recordMissing:
            Self.log.error("iCloud refused history. Are CompletionRecord and Removal in the production schema?")
            ledger.historyPausedUntil = now.addingTimeInterval(24 * 3600)
        case let problem?:
            throw problem
        case nil:
            ledger.historyPausedUntil = nil
            try await dropOldHistory(ledger: &ledger, now: now)
        }
        try ledgerFile.save(ledger)
    }

    private func unsentHistory(ledger: SyncLedger, now: Date) throws -> [CloudSave] {
        let cutoff = SharedHistory.cutoff(now: now)
        let recent = try context.fetch(
            FetchDescriptor<CompletionRecord>(predicate: #Predicate { $0.completedAt >= cutoff })
        )
        let completions = recent
            .filter { ledger.completions[$0.id] == nil && ledger.records[CloudKind.chore.name(for: $0.taskID)] != nil }
            .map { completion in
                CloudSave(
                    name: CloudKind.completion.name(for: completion.id),
                    kind: CloudKind.completion.rawValue,
                    values: CompletionRecord.syncFields.values(of: completion)
                )
            }
        let removals = removalLog.entries
            .filter { ledger.removals[$0.cloudName] == nil && ledger.knows($0) }
            .map { CloudSave(name: $0.cloudName, kind: CloudKind.removal.rawValue, values: $0.cloudValues) }
        return completions + removals
    }

    /// Clears out completions, and notes about taken back ones, that nobody asks for anymore. The iPhones keep theirs.
    private func dropOldHistory(ledger: inout SyncLedger, now: Date) async throws {
        // Some days later than when iPhones stop sending, so that one with a slow clock doesn't send them again.
        let cutoff = SharedHistory.cutoff(now: now).addingTimeInterval(-10 * 24 * 3600)
        let completions = ledger.completions.filter { $0.value < cutoff }.map { CloudKind.completion.name(for: $0.key) }
        let removals = ledger.removals.filter { $0.value.subject == .completion && $0.value.date < cutoff }.map(\.key)
        let names = Array((completions + removals).prefix(Self.batchSize))
        guard !names.isEmpty else { return }
        // Only tidying up, so if it doesn't work it can wait for the next sync.
        let wereDeleted = (try? await zone.delete(names)) != nil
        try Task.checkCancellation()
        if wereDeleted { names.forEach { ledger.forgetHistory(name: $0) } }
    }
}
