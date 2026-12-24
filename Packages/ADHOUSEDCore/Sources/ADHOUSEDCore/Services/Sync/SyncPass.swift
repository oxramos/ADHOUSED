import Foundation
import SwiftData

/// Everything iCloud reported since the last sync, or everything it has when `isComplete`.
struct FetchedChanges {
    var records: [String: CloudRecord] = [:]
    var deletedNames: Set<String> = []
    var token: Data?
    var isComplete: Bool
}

/// A record on its way to iCloud, with what the ledger should remember once it arrived.
struct PendingSave {
    let save: CloudSave
    let record: SyncRecord
}

/// One comparison of this iPhone with iCloud. It runs in one go without waiting for anything, so nobody can change a
/// chore while it is being compared.
@MainActor
struct SyncPass {
    private(set) var ledger: SyncLedger
    private(set) var saves: [PendingSave] = []
    private(set) var changedThisPhone = false

    /// Chores and people that were deleted at some point but are here again, because someone edited them later.
    private(set) var cameBack: Set<UUID> = []

    private let before: SyncLedger
    private let fetched: FetchedChanges
    private let removals: [RemovalLog.Entry]
    private let ownsHome: Bool
    private let context: ModelContext
    private let preferences: ADHOUSEDPreferences
    private let now: Date
    private var removedAt: [UUID: Date] = [:]
    /// The chores this iPhone has once everything is merged.
    private var choreIDs: Set<UUID> = []
    private var datesTakenBack: Set<SyncValue> = []

    init(
        ledger: SyncLedger,
        fetched: FetchedChanges,
        removals: [RemovalLog.Entry],
        ownsHome: Bool,
        context: ModelContext,
        preferences: ADHOUSEDPreferences,
        now: Date
    ) {
        before = ledger
        self.ledger = ledger
        self.fetched = fetched
        self.removals = removals
        self.ownsHome = ownsHome
        self.context = context
        self.preferences = preferences
        self.now = now
    }

    /// Compares everything and changes the rows on this iPhone. Saving them is up to the caller.
    mutating func run() throws {
        noteHistoryAndRemovals()
        let household = try household()
        ledger.homeID = household.id
        try mergeHome(household)
        try mergePeople(in: household)
        // Taking back a completion changes the chore too, so the chores have to wait for it.
        let newCompletions = try catchUpWithHistory()
        try mergeChores(in: household)
        for completion in newCompletions where choreIDs.contains(completion.choreID) {
            insert(completion, in: household)
        }
        // The history of a chore that was deleted here isn't here anymore. Reading everything again brings it back.
        ledger.token = cameBack.isEmpty ? fetched.token : nil
        ledger.unconfirmed = [:]
        ledger.isJoining = false
    }

    // MARK: Home

    private func household() throws -> Household {
        if let existing = try TaskActionService.home(in: context) { return existing }
        // Someone who joined before setting up a home of their own. Everything about it comes from iCloud.
        let id = fetched.records[CloudKind.homeName]?.values["householdUUID"]?.text.flatMap(UUID.init(uuidString:))
        let household = Household(id: id ?? UUID(), name: "Our home", createdAt: now, updatedAt: .distantPast)
        context.insert(household)
        return household
    }

    private mutating func mergeHome(_ household: Household) throws {
        let (name, now) = (CloudKind.homeName, now)
        let home = SyncedHome(household: household, preferences: preferences)
        var local = home.record
        var base = before.records[name]?.record
        if before.isJoining {
            // Their name and hours replace the ones here, whichever is newer. Breaks and own chores are combined.
            local.editedAt = .distantPast
            base = nil
        }
        let remote = remoteEntry(name) { record in
            SyncedHome.record(
                fromCloud: record.values,
                editedAt: record.editDate,
                base: base,
                local: local,
                now: now
            )
        }
        // Only its owner can put a home into iCloud. For everyone else, no home means that it isn't shared anymore.
        guard remote != nil || ownsHome else { throw CloudSyncError.homeGone }

        let decision = SyncMerge.decide(
            base: agreed(name, base: base, remote: remote, rules: SyncedHome.rules),
            local: local,
            remote: remote?.record,
            rules: SyncedHome.rules
        )
        if case .update(let record) = decision.local {
            home.apply(record)
            changedThisPhone = true
        }
        if remote != nil, !preferences.hasCompletedOnboarding { preferences.hasCompletedOnboarding = true }
        guard let push = decision.push else { return }
        var values = SyncedHome.cloudValues(of: push)
        values["updatedAt"] = SyncValue(push.editedAt)
        if remote == nil { values["householdUUID"] = .text(household.id.uuidString) }
        queue(push, name: name, kind: .home, values: values, replacing: remote, rules: SyncedHome.rules)
    }

    // MARK: People

    private mutating func mergePeople(in household: Household) throws {
        let rows = try TaskActionService.people(in: context)
        let people = Dictionary(rows.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var count = rows.count

        for id in ids(of: .person, and: people.keys) {
            let name = CloudKind.person.name(for: id)
            let person = people[id]
            let base = before.records[name]?.record
            let remote = remoteEntry(name) { record in
                let values = record.values(named: HouseholdMember.syncFields.map(\.name))
                // A person's record has no edit date of its own, so the time iCloud saved it stands in. Version 1
                // sometimes saves the same values again, which isn't an edit.
                let editedAt = values == base?.values ? base?.editedAt : record.stamp.savedAt
                return SyncRecord(values: values, editedAt: editedAt ?? .distantPast)
            }
            let decision = SyncMerge.decide(
                base: agreed(name, base: base, remote: remote, rules: HouseholdMember.syncRules),
                local: person?.syncRecord,
                remote: remote?.record,
                removedAt: removedAt[id],
                rules: HouseholdMember.syncRules
            )
            switch decision.local {
            case .keep:
                break
            case .insert(let record):
                let newcomer = HouseholdMember(
                    id: id,
                    householdID: household.id,
                    displayName: "Someone",
                    sortOrder: count,
                    createdAt: remote?.stamp.createdAt ?? now
                )
                newcomer.apply(record)
                context.insert(newcomer)
                count += 1
                noteReturn(of: id)
            case .update(let record):
                person?.apply(record)
                changedThisPhone = true
            case .delete:
                if let person { context.delete(person) }
                changedThisPhone = true
            }
            guard let push = decision.push else { continue }
            var values = push.values
            values["memberUUID"] = .text(id.uuidString)
            queue(push, name: name, kind: .person, values: values, replacing: remote, rules: HouseholdMember.syncRules)
        }
    }

    // MARK: Chores

    private mutating func mergeChores(in household: Household) throws {
        let rows = try context.fetch(FetchDescriptor<ChoreTask>())
        let chores = Dictionary(rows.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        choreIDs = Set(chores.keys)

        for id in ids(of: .chore, and: chores.keys) {
            let name = CloudKind.chore.name(for: id)
            let chore = chores[id]
            let remote = remoteEntry(name) { record in
                SyncRecord(values: record.values(named: ChoreTask.syncFields.map(\.name)), editedAt: record.editDate)
            }
            let decision = SyncMerge.decide(
                base: agreed(name, base: before.records[name]?.record, remote: remote, rules: ChoreTask.syncRules),
                local: chore?.syncRecord,
                remote: remote?.record,
                removedAt: removedAt[id],
                rules: ChoreTask.syncRules
            )
            switch decision.local {
            case .keep:
                break
            case .insert(let record):
                let created = min(remote?.stamp.createdAt ?? now, record.editedAt)
                let newcomer = ChoreTask(id: id, householdID: household.id, title: "Shared chore", createdAt: created)
                newcomer.apply(record)
                context.insert(newcomer)
                choreIDs.insert(id)
                noteReturn(of: id)
            case .update(let record):
                chore?.apply(record)
                changedThisPhone = true
            case .delete:
                if let chore {
                    try TaskActionService.deleteHistory(of: id, in: context)
                    context.delete(chore)
                }
                choreIDs.remove(id)
                changedThisPhone = true
            }
            guard let push = decision.push else { continue }
            var values = push.values
            values["taskUUID"] = .text(id.uuidString)
            values["updatedAt"] = SyncValue(push.editedAt)
            queue(push, name: name, kind: .chore, values: values, replacing: remote, rules: ChoreTask.syncRules)
        }
    }

    // MARK: History

    /// Remembers which completions and deletions iCloud has, and works out when each thing was last deleted.
    private mutating func noteHistoryAndRemovals() {
        if fetched.isComplete {
            ledger.records = [:]
            ledger.completions = [:]
            ledger.removals = [:]
        }
        for name in fetched.deletedNames { ledger.forgetHistory(name: name) }
        for record in fetched.records.values {
            ledger.noteHistory(name: record.name, kind: record.kind, values: record.values)
        }
        for removal in ledger.removals.values + removals {
            removedAt[removal.id] = max(removedAt[removal.id] ?? .distantPast, removal.date)
        }
        for (id, date) in ledger.completions where removedAt[id] != nil { datesTakenBack.insert(SyncValue(date)) }
    }

    /// Takes out completions that someone took back, and returns the ones that someone added.
    private mutating func catchUpWithHistory() throws -> [NewCompletion] {
        let cutoff = SharedHistory.cutoff(now: now)
        let recent = try context.fetch(FetchDescriptor<CompletionRecord>(
            predicate: #Predicate { $0.completedAt >= cutoff },
            sortBy: [SortDescriptor(\.completedAt)]
        ))
        for completion in recent {
            if removedAt[completion.id] != nil {
                try CompletionHistory.remove(completion, in: context)
                changedThisPhone = true
            } else {
                forgetDatesTakenBack(completion)
            }
        }

        let known = Set(recent.map(\.id))
        let new = fetched.records.values.compactMap(NewCompletion.init)
            .filter { $0.completedAt >= cutoff && !known.contains($0.id) && removedAt[$0.id] == nil }
            .sorted { $0.completedAt < $1.completedAt }
        for completion in new where !completion.isPartial { try countAsDone(completion) }
        return new
    }

    /// Someone here took back a completion, or set the date by hand, without knowing that someone else had done the
    /// chore too. It still counts as done that time.
    private func countAsDone(_ completion: NewCompletion) throws {
        let name = CloudKind.chore.name(for: completion.choreID)
        guard let known = before.unconfirmed[name] ?? before.records[name]?.record,
              let chore = try TaskActionService.chore(completion.choreID, in: context),
              chore.lastCompletedAt.map(SyncValue.init) != known["lastCompletedAt"],
              completion.completedAt > chore.lastCompletedAt ?? .distantPast else { return }
        chore.lastCompletedAt = completion.completedAt
        chore.lastCompletedByMemberID = completion.memberID
    }

    private mutating func insert(_ new: NewCompletion, in household: Household) {
        let completion = CompletionRecord(
            id: new.id,
            taskID: new.choreID,
            householdID: household.id,
            completedAt: new.completedAt
        )
        CompletionRecord.syncFields.apply(new.values, to: completion)
        forgetDatesTakenBack(completion)
        context.insert(completion)
        changedThisPhone = true
    }

    /// Whoever finished the chore may not have known yet that the time before had been taken back. Undoing this one
    /// mustn't bring that one back.
    private func forgetDatesTakenBack(_ completion: CompletionRecord) {
        guard let previous = completion.previousLastCompletedAt, datesTakenBack.contains(SyncValue(previous)) else { return }
        completion.previousLastCompletedAt = nil
        completion.previousLastCompletedByMemberID = nil
    }

    // MARK: Pieces

    /// What iCloud has under a name now. Remembers it in the ledger, because this iPhone is taking it in.
    private mutating func remoteEntry(_ name: String, read: (CloudRecord) -> SyncRecord) -> SyncLedger.Entry? {
        let entry: SyncLedger.Entry? = if let record = fetched.records[name] {
            SyncLedger.Entry(record: read(record), stamp: record.stamp)
        } else if fetched.isComplete || fetched.deletedNames.contains(name) {
            nil
        } else {
            before.records[name]
        }
        ledger.records[name] = entry
        return entry
    }

    private func agreed(
        _ name: String,
        base: SyncRecord?,
        remote: SyncLedger.Entry?,
        rules: SyncRules
    ) -> SyncRecord? {
        SyncMerge.agreed(base: base, sent: before.unconfirmed[name], remote: remote?.record, rules: rules)
    }

    private func ids(of kind: CloudKind, and local: some Sequence<UUID>) -> [UUID] {
        let names = Set(before.records.keys).union(fetched.records.keys)
        return Set(names.compactMap(kind.id(in:))).union(local).sorted { $0.uuidString < $1.uuidString }
    }

    private mutating func noteReturn(of id: UUID) {
        changedThisPhone = true
        if removedAt[id] != nil { cameBack.insert(id) }
    }

    private mutating func queue(
        _ record: SyncRecord,
        name: String,
        kind: CloudKind,
        values: [String: SyncValue],
        replacing remote: SyncLedger.Entry?,
        rules: SyncRules
    ) {
        let save = CloudSave(
            name: name,
            kind: kind.rawValue,
            values: values,
            emptied: rules.optional.filter { record[$0] == nil }.sorted(),
            original: remote?.stamp.original
        )
        saves.append(PendingSave(save: save, record: record))
    }
}

/// A completion that someone else added.
private struct NewCompletion {
    let id: UUID
    let choreID: UUID
    let completedAt: Date
    let values: [String: SyncValue]

    init?(_ record: CloudRecord) {
        guard record.kind == CloudKind.completion.rawValue,
              let id = CloudKind.completion.id(in: record.name),
              let choreID = record.values["taskUUID"]?.text.flatMap(UUID.init(uuidString:)),
              let completedAt = record.values["completedAt"]?.date else { return nil }
        self.id = id
        self.choreID = choreID
        self.completedAt = completedAt
        values = record.values
    }

    var isPartial: Bool { values["isPartial"] == .number(1) }
    var memberID: UUID? { values["completedByMemberID"]?.text.flatMap(UUID.init(uuidString:)) }
}

private extension CloudRecord {
    /// When someone last edited it, or when iCloud saved it for records that don't say.
    var editDate: Date {
        values["updatedAt"]?.date ?? stamp.savedAt ?? .distantPast
    }

    func values(named names: [String]) -> [String: SyncValue] {
        let names = Set(names)
        return values.filter { names.contains($0.key) }
    }
}
