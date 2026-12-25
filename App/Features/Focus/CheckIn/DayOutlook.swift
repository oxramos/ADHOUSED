import ADHOUSEDCore

/// What a check-in would mean for today, in words.
struct DayOutlook: Equatable {
    /// "That's 3 chores, about 14 minutes. 4 can wait."
    let summary: String
    /// Which ones come first.
    let details: String?

    init(for capacity: DailyCapacity, in home: HouseholdSnapshot) {
        let plan = home.plan(home.dueForMe, for: capacity)
        guard !plan.fits.isEmpty else {
            summary = "Nothing is due today, so the day is yours."
            details = nil
            return
        }
        let minutes = plan.fits.reduce(0) { $0 + max(1, $1.chore.estimatedMinutes) }
        let length = ChorePhrase.roughDuration(minutes: minutes)
        let size = "That's \(ChorePhrase.chores(plan.fits.count)), about \(length)."
        summary = plan.canWait.isEmpty ? size : "\(size) \(plan.canWait.count) can wait."

        let start = "First up: \(plan.fits.prefix(2).map(\.chore.title).joined(separator: ", then "))."
        // The plan always has one chore in it, even when the shortest takes longer than there is time.
        let isTooLong = capacity.minutesAvailable.map { minutes > $0 } ?? false
        details = isTooLong ? "\(start) It's a little longer, so a start is enough." : start
    }
}
