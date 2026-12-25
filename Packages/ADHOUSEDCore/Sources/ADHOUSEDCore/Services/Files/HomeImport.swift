import Foundation
import SwiftData

/// Adds the chores, people and history in a file to the home on this iPhone.
///
/// Nothing that's here goes away. When the file and this iPhone have the same chore, the newer edit wins. A chore that
/// was deleted here comes back, because opening the file asks for it.
@MainActor
struct HomeImport {
    private let file: HomeFile
    private let context: ModelContext
    private let preferences: ADHOUSEDPreferences
    /// When things that aren't here anymore were deleted.
    private let removedAt: [UUID: Date]
    private let now: Date
    private let household: Household
    /// Whether the file is about the home on this iPhone and has a newer version of its name and hours.
    private let isNewerHome: Bool
    private var chores: [UUID: ChoreTask]
    /// Chores that were edited here after the file was written.
    private var newerHere: Set<UUID> = []

    init(
        _ file: HomeFile,
        in context: ModelContext,
        preferences: ADHOUSEDPreferences,
        removals: [RemovalLog.Entry],
        now: Date
    ) throws {
        self.file = file
        self.context = context
        self.preferences = preferences
        self.now = now
        removedAt = Dictionary(removals.map { ($0.id, $0.date) }, uniquingKeysWith: max)
        chores = try context.fetch(FetchDescriptor<ChoreTask>()).byID(\.id)
        if let existing = try TaskActionService.home(in: context) {
            household = existing
            let editedAt = file.householdUpdatedAt ?? file.exportedAt
            // Someone else's file adds its chores. It doesn't rename the home, and it doesn't bring a break along.
            isNewerHome = chores.isEmpty
                || existing.id == file.householdID && !existing.updatedAt.isClearlyLater(than: editedAt)
        } else {
            household = Household(id: file.householdID, createdAt: now, updatedAt: now)
            isNewerHome = true
        }
    }

    /// Changes the rows on this iPhone. Saving them is up to the caller.
    mutating func addRows() throws {
        if household.modelContext == nil { context.insert(household) }
        if isNewerHome {
            household.name = file.householdName
            household.awakeStartMinutes = file.awakeStartMinutes
            household.awakeEndMinutes = file.awakeEndMinutes
            household.noteEdit(at: now)
        }
        try addPeople()
        addChores()
        try addCompletions()
        try addPostponements()
    }

    /// Changes the settings that belong to the home. Only once the rows are saved, because settings can't be taken back.
    func addSettings() {
        if let breaks = file.vacationBreaks, isNewerHome {
            // Chores have already made up for the breaks that are over.
            let new = breaks.filter { $0.endDate > now }
            preferences.vacationBreaks = (new + preferences.vacationBreaks.missing(in: new))
                .sorted { $0.startDate < $1.startDate }
        }
        if let templates = file.customCatalogTemplates {
            preferences.customCatalogTemplates += templates.missing(in: preferences.customCatalogTemplates)
        }
        if let summary = file.openChoresDigestConfig, isNewerHome { preferences.openChoresDigestConfig = summary }
    }

    // MARK: Pieces

    private func addPeople() throws {
        var people = try TaskActionService.people(in: context).byID(\.id)
        for record in file.members {
            // Version 1 didn't note when someone was renamed.
            let filed = SyncRecord(values: record.values, editedAt: record.updatedAt ?? .distantPast)
            if let person = people[record.id] {
                person.apply(merged(filed, into: person.syncRecord, rules: HouseholdMember.syncRules))
            } else {
                let newcomer = HouseholdMember(
                    id: record.id,
                    householdID: household.id,
                    displayName: "Someone",
                    createdAt: record.createdAt ?? now
                )
                newcomer.apply(restored(filed, id: record.id))
                context.insert(newcomer)
                people[record.id] = newcomer
            }
        }
    }

    private mutating func addChores() {
        for record in file.tasks {
            let filed = SyncRecord(values: record.values, editedAt: record.updatedAt ?? file.exportedAt)
            if let chore = chores[record.id] {
                if chore.updatedAt.isClearlyLater(than: filed.editedAt) { newerHere.insert(chore.id) }
                chore.apply(merged(filed, into: chore.syncRecord, rules: ChoreTask.syncRules))
            } else {
                let created = record.createdAt ?? min(filed.editedAt, now)
                let newcomer = ChoreTask(id: record.id, householdID: household.id, title: "Chore", createdAt: created)
                newcomer.apply(restored(filed, id: record.id))
                context.insert(newcomer)
                chores[record.id] = newcomer
            }
        }
    }

    private func addCompletions() throws {
        var known = Set(try context.fetch(FetchDescriptor<CompletionRecord>()).map(\.id))
        for record in file.completions ?? [] {
            let completion = CompletionRecord(id: record.id, taskID: record.id, householdID: household.id)
            CompletionRecord.syncFields.apply(record.values, to: completion)
            // Someone may have taken it back after the file was written.
            guard let chore = chores[completion.taskID], removedAt[record.id] == nil,
                  known.insert(record.id).inserted else { continue }
            context.insert(completion)
            if newerHere.contains(chore.id) { countAsDone(completion, for: chore) }
        }
    }

    private func addPostponements() throws {
        var known = Set(try context.fetch(FetchDescriptor<DeferralEvent>()).map(\.id))
        for record in file.postponements ?? [] {
            let postponement = DeferralEvent(id: record.id, taskID: record.id, householdID: household.id)
            DeferralEvent.syncFields.apply(record.values, to: postponement)
            guard chores[postponement.taskID] != nil, known.insert(record.id).inserted else { continue }
            context.insert(postponement)
        }
    }

    /// The newer version of the chore here may not know that someone with another copy of the home did it.
    private func countAsDone(_ completion: CompletionRecord, for chore: ChoreTask) {
        guard !completion.isPartial,
              completion.completedAt.isClearlyLater(than: chore.lastCompletedAt ?? .distantPast) else { return }
        chore.lastCompletedAt = completion.completedAt
        chore.lastCompletedByMemberID = completion.completedByMemberID
        chore.noteEdit(at: now)
    }

    private func merged(_ filed: SyncRecord, into local: SyncRecord, rules: SyncRules) -> SyncRecord {
        // Files keep whole seconds, so what's here is the more exact version of the same date.
        var filed = filed
        if !local.editedAt.isClearlyLater(than: filed.editedAt), !filed.editedAt.isClearlyLater(than: local.editedAt) {
            filed.editedAt = local.editedAt
        }
        for (name, value) in filed.values {
            guard let date = value.date, let exact = local[name]?.date, abs(exact.timeIntervalSince(date)) < 1 else { continue }
            filed.values[name] = local[name]
        }
        return SyncMerge.merge(base: nil, local: local, remote: filed, rules: rules)
    }

    /// Something that was deleted only stays when it's newer than its deletion. The other iPhones would delete it again.
    private func restored(_ filed: SyncRecord, id: UUID) -> SyncRecord {
        guard let removedAt = removedAt[id] else { return filed }
        return SyncRecord(values: filed.values, editedAt: max(now, removedAt.addingTimeInterval(SyncMerge.editStep)))
    }
}

private extension Date {
    /// Later by more than the fraction of a second that a file leaves out.
    func isClearlyLater(than other: Date) -> Bool {
        timeIntervalSince(other) >= 1
    }
}

private extension Array {
    func byID(_ id: (Element) -> UUID) -> [UUID: Element] {
        Dictionary(map { (id($0), $0) }, uniquingKeysWith: { first, _ in first })
    }
}

private extension Array where Element: Identifiable {
    func missing(in others: [Element]) -> [Element] {
        let ids = Set(others.map(\.id))
        return filter { !ids.contains($0.id) }
    }
}
