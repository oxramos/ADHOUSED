import ADHOUSEDCore

extension ChoreTask {
    /// New chores are given a made-up last date so they come up on different days. Kept as "last done" it would tell
    /// people they did something three days ago that nobody has done yet, so it moves to where only freshness looks.
    func startNotDoneYet() {
        freshnessAnchorDate = lastCompletedAt
        lastCompletedAt = nil
    }
}
