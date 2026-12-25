import ADHOUSEDCore

extension RoomSummary {
    /// "2 due", "Fresh" or "Nothing due".
    var status: String {
        if dueCount > 0 { return "\(dueCount) due" }
        return stage == .fresh ? "Fresh" : "Nothing due"
    }

    /// "2 chores due, 60% fresh".
    var spokenStatus: String {
        let due = dueCount > 0 ? "\(ChorePhrase.chores(dueCount)) due" : "nothing due"
        return "\(due), \(HomeOutlook.spoken(freshness: freshness))"
    }
}
