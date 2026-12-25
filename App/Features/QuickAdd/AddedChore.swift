import ADHOUSEDCore
import Foundation
import SwiftData

/// A chore that was added a moment ago, with what it takes to undo that.
struct AddedChore: Identifiable {
    let id: UUID
    let title: String
    /// "Due tomorrow · Every week".
    let facts: [String]
    /// It was in the home before, archived.
    let wasArchived: Bool
    /// The line it came from, to put back in the field.
    let entry: QuickAddEntry

    init(_ chore: ChoreTask, from entry: QuickAddEntry, wasArchived: Bool = false, now: Date = .now) {
        id = chore.id
        title = chore.title
        let due = ChorePhrase.due(for: chore, freshness: FreshnessCalculator.snapshot(for: chore, now: now), now: now)
        // "Every week, when you can" already says there's no due date.
        facts = [chore.isFlexibleWhenAble && chore.lastCompletedAt == nil ? nil : due, ChorePhrase.schedule(for: chore)]
            .compactMap { $0 }
        self.wasArchived = wasArchived
        self.entry = entry
    }

    @MainActor
    static func undo(_ chores: [AddedChore], in context: ModelContext) throws {
        try TaskActionService.deleteChores(taskIDs: chores.filter { !$0.wasArchived }.map(\.id), in: context)
        for chore in chores where chore.wasArchived {
            try TaskActionService.setArchived(true, taskID: chore.id, in: context)
        }
    }
}
