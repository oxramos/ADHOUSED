import ADHOUSEDCore
import Foundation
import SwiftData

extension ModelContext {
    /// A chore as it is now, or `nil` once it's deleted or archived. For undo and other things that happen later,
    /// when the chore someone started with may be gone.
    func activeChore(_ id: UUID) -> ChoreTask? {
        let match = try? fetch(FetchDescriptor<ChoreTask>(predicate: #Predicate { $0.id == id })).first
        return match.flatMap { $0.isArchived ? nil : $0 }
    }
}
