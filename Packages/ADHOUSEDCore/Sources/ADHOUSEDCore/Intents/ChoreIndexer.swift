import CoreSpotlight
import Foundation

/// Keeps the chores in Spotlight in step with the app, so that a search on the Home Screen finds them. A tap on one
/// opens it with `OpenChoreIntent`.
@MainActor
public enum ChoreIndexer {
    /// What this launch has put into the index. `nil` until then, and after something went wrong, because nobody knows
    /// what is in there.
    private static var indexed: [ChoreEntity.ID: ChoreEntity]?
    private static var latest: Task<Void, Never>?

    /// Call this at launch and whenever chores change, with all of them. Archived ones are left out.
    public static func update(with chores: [ChoreTask]) async {
        guard CSSearchableIndex.isIndexingAvailable() else { return }
        let entities = chores.filter { !$0.isArchived }.map(ChoreEntity.init)
        let previous = latest
        let update = Task {
            // One after the other, so that older chores can't end up on top of newer ones.
            await previous?.value
            await replaceIndex(with: entities)
        }
        latest = update
        await update.value
    }

    private static func replaceIndex(with chores: [ChoreEntity]) async {
        let index = CSSearchableIndex(name: "Chores")
        do {
            if let indexed {
                let gone = Set(indexed.keys).subtracting(chores.map(\.id))
                if !gone.isEmpty {
                    try await index.deleteAppEntities(identifiedBy: Array(gone), ofType: ChoreEntity.self)
                }
            } else {
                try await index.deleteAppEntities(ofType: ChoreEntity.self)
            }
            let changed = chores.filter { indexed?[$0.id] != $0 }
            if !changed.isEmpty { try await index.indexAppEntities(changed) }
            indexed = Dictionary(chores.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        } catch {
            // Nobody waits for this, so it's enough to start over with the next change.
            indexed = nil
        }
    }
}
