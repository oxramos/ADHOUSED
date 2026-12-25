import ADHOUSEDCore

extension HouseholdSnapshot {
    /// Everything that was done, newest first. A win that was just taken back stays in `completions` until the next
    /// snapshot is made, but it can't be read any more.
    var wins: some Collection<CompletionRecord> { completions.lazy.filter(\.stillExists) }

    /// Active and archived chores. The history has both.
    var everyChore: [ChoreTask] { (chores.map(\.chore) + archivedChores).filter(\.stillExists) }
}
