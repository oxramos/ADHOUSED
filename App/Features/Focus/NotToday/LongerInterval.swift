import ADHOUSEDCore

extension ChoreInterval {
    /// Rhythms people actually use, for "do it less often".
    private static let steps = [
        ChoreInterval(count: 1, unit: .days), ChoreInterval(count: 2, unit: .days),
        ChoreInterval(count: 3, unit: .days), ChoreInterval(count: 5, unit: .days),
        ChoreInterval(count: 1, unit: .weeks), ChoreInterval(count: 10, unit: .days),
        ChoreInterval(count: 2, unit: .weeks), ChoreInterval(count: 3, unit: .weeks),
        ChoreInterval(count: 1, unit: .months), ChoreInterval(count: 2, unit: .months),
        ChoreInterval(count: 3, unit: .months), ChoreInterval(count: 4, unit: .months),
        ChoreInterval(count: 6, unit: .months), ChoreInterval(count: 12, unit: .months)
    ]

    /// The next longer rhythm that makes a difference, or `nil` for chores that are rare already.
    var nextLonger: ChoreInterval? {
        Self.steps.first { $0.approximateDays >= approximateDays * 1.3 }
    }
}
