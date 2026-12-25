import Foundation
import SwiftData

/// Why someone can't be removed from the home.
public enum PersonRemovalError: LocalizedError {
    case onlyPersonLeft

    public var errorDescription: String? {
        "Someone has to live here. Add another person first, then remove this one."
    }
}

/// Deleting for good. A shared home forgets these things on every iPhone, so each one is noted in `RemovalLog`.
public extension TaskActionService {
    /// Deletes a chore together with its history. Archiving keeps both.
    static func deleteChore(taskID: UUID, in context: ModelContext, now: Date = .now) throws {
        try deleteChores(taskIDs: [taskID], in: context, now: now)
    }

    /// Deletes several chores together with their history, for example to take back adding them from the catalog.
    static func deleteChores(taskIDs: [UUID], in context: ModelContext, now: Date = .now) throws {
        let ids = Set(taskIDs)
        let chores = try context.fetch(FetchDescriptor<ChoreTask>()).filter { ids.contains($0.id) }
        guard !chores.isEmpty else { return }
        let removals = chores.map {
            RemovalLog.Entry(id: $0.id, subject: .chore, date: removalDate(lastEdit: $0.updatedAt, now: now))
        }
        try save(in: context) {
            for chore in chores {
                try deleteHistory(of: chore.id, in: context)
                context.delete(chore)
            }
        }
        RemovalLog.current.add(removals, now: now)
        FocusTimerController.shared.reconcile(in: context)
        awaitableReconcileAndReloadWidgets(in: context, now: now)
    }

    /// Removes someone from the home. Their chores go to the people who take turns with them, or to anyone.
    /// What they did stays in the history.
    static func removePerson(
        memberID: UUID,
        in context: ModelContext,
        preferences: ADHOUSEDPreferences = .shared,
        now: Date = .now
    ) throws {
        let people = try people(in: context)
        guard let person = people.first(where: { $0.id == memberID }) else { return }
        let others = people.filter { $0.id != memberID }
        guard !others.isEmpty else { throw PersonRemovalError.onlyPersonLeft }

        let removal = RemovalLog.Entry(
            id: memberID,
            subject: .person,
            date: removalDate(lastEdit: person.updatedAt, now: now)
        )
        try save(in: context) {
            let livingHere = Set(others.map(\.id))
            for chore in try context.fetch(FetchDescriptor<ChoreTask>()) where chore.dropPeople(notIn: livingHere) {
                chore.noteEdit(at: now)
            }
            context.delete(person)
        }
        RemovalLog.current.add([removal], now: now)

        if preferences.activeMemberID == memberID { preferences.activeMemberID = others.first?.id }
        awaitableReconcileAndReloadWidgets(in: context, now: now)
    }

    /// Later than the last edit even if that edit came from an iPhone whose clock runs ahead, because an edit made
    /// after a deletion brings the thing back.
    private static func removalDate(lastEdit: Date?, now: Date) -> Date {
        max(now, (lastEdit ?? .distantPast).addingTimeInterval(1))
    }

    internal static func deleteHistory(of choreID: UUID, in context: ModelContext) throws {
        let completions = FetchDescriptor<CompletionRecord>(predicate: #Predicate { $0.taskID == choreID })
        for completion in try context.fetch(completions) { context.delete(completion) }
        let postponements = FetchDescriptor<DeferralEvent>(predicate: #Predicate { $0.taskID == choreID })
        for postponement in try context.fetch(postponements) { context.delete(postponement) }
    }
}
