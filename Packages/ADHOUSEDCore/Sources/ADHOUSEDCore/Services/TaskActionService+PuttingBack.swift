import Foundation
import SwiftData

/// Taking back a completion, with a way to change one's mind.
public extension TaskActionService {
    /// A completion that was taken back, and everything that changed with it.
    struct RemovedCompletion {
        let choreID: UUID
        let householdID: UUID
        let completion: [String: SyncValue]
        /// What the chore said about its last time, its turn and so on, before that changed.
        let chore: [String: SyncValue?]
        /// The same for the completions that came later, by their ids.
        let later: [UUID: [String: SyncValue?]]
    }

    /// Takes back one completion. Returns what it takes to put it back, or `nil` when it was gone already.
    static func removeCompletion(
        _ completionID: UUID,
        in context: ModelContext,
        now: Date = .now
    ) throws -> RemovedCompletion? {
        guard let completion = try context.fetch(
            FetchDescriptor<CompletionRecord>(predicate: #Predicate { $0.id == completionID })
        ).first else { return nil }
        let (choreID, householdID) = (completion.taskID, completion.householdID)
        let values = CompletionRecord.syncFields.values(of: completion)
        let before = try state(of: choreID, without: completionID, in: context)

        guard try undoLastCompletion(taskID: choreID, explicitCompletionID: completionID, in: context, now: now) else {
            return nil
        }
        let after = try state(of: choreID, without: completionID, in: context)
        return RemovedCompletion(
            choreID: choreID,
            householdID: householdID,
            completion: values,
            chore: before.chore.changes(to: after.chore),
            later: before.others.reduce(into: [:]) { later, entry in
                later[entry.key] = entry.value.changes(to: after.others[entry.key] ?? [:])
            }
        )
    }

    /// Puts a completion back after all. Whatever else was changed about the chore since stays.
    static func putBack(
        _ removed: RemovedCompletion,
        in context: ModelContext,
        now: Date = .now
    ) throws {
        let choreID = removed.choreID
        // It gets a new id, because every iPhone in the home was told to forget the old one.
        let completion = CompletionRecord(taskID: choreID, householdID: removed.householdID)
        CompletionRecord.syncFields.apply(removed.completion, to: completion)
        let others = try completions(of: choreID, in: context)
        try save(in: context) {
            context.insert(completion)
            for other in others {
                if let values = removed.later[other.id] { CompletionRecord.syncFields.restore(values, to: other) }
            }
            if let chore = try chore(choreID, in: context) {
                ChoreTask.syncFields.restore(removed.chore, to: chore)
                chore.noteEdit(at: now)
            }
        }
        awaitableReconcileAndReloadWidgets(in: context, now: now)
    }

    private static func state(
        of choreID: UUID,
        without completionID: UUID,
        in context: ModelContext
    ) throws -> (chore: [String: SyncValue], others: [UUID: [String: SyncValue]]) {
        let chore = try chore(choreID, in: context).map { ChoreTask.syncFields.values(of: $0) } ?? [:]
        let others = try completions(of: choreID, in: context)
            .filter { $0.id != completionID }
            .map { ($0.id, CompletionRecord.syncFields.values(of: $0)) }
        return (chore, Dictionary(others, uniquingKeysWith: { first, _ in first }))
    }

    private static func completions(of choreID: UUID, in context: ModelContext) throws -> [CompletionRecord] {
        try context.fetch(FetchDescriptor<CompletionRecord>(predicate: #Predicate { $0.taskID == choreID }))
    }
}

private extension [String: SyncValue] {
    /// The values that are different in `other`, as they are here. `nil` stands for one that's empty here.
    func changes(to other: Self) -> [String: SyncValue?] {
        Set(keys).union(other.keys).reduce(into: [:]) { changes, name in
            if self[name] != other[name] { changes.updateValue(self[name], forKey: name) }
        }
    }
}

private extension Array {
    func restore<Model>(_ values: [String: SyncValue?], to model: Model) where Element == SyncField<Model> {
        for field in self {
            if let value = values[field.name] { field.apply(value, to: model) }
        }
    }
}
