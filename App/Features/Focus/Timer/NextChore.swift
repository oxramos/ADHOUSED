import ADHOUSEDCore

/// What to offer right after a chore. Short ones in the same room come first, because they take the least to start.
enum NextChore {
    /// `nil` when nothing else is due, or when the rest doesn't fit into today's check-in.
    static func pick(after finished: ChoreTask, from home: HouseholdSnapshot) -> ChoreItem? {
        let due = home.dueForMe
        let today = home.capacity.map { home.plan(due, for: $0).fits } ?? due
        let others = today.filter { $0.id != finished.id }
        let nearby = others.filter { $0.chore.room == finished.room }
        for group in [nearby.filter(isShort), others.filter(isShort), nearby, others] {
            if let best = home.bestChore(among: group, for: home.capacity) { return best }
        }
        return nil
    }

    private static func isShort(_ item: ChoreItem) -> Bool {
        item.chore.estimatedMinutes <= 10
    }
}
