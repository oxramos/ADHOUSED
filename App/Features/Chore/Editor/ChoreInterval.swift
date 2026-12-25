import ADHOUSEDCore

/// How often a chore comes around: "every 2 weeks".
struct ChoreInterval: Hashable {
    var count: Int
    var unit: IntervalUnit

    /// The rhythms most chores have, offered as one-tap choices.
    static let common = [
        ChoreInterval(count: 1, unit: .days),
        ChoreInterval(count: 2, unit: .days),
        ChoreInterval(count: 1, unit: .weeks),
        ChoreInterval(count: 2, unit: .weeks),
        ChoreInterval(count: 1, unit: .months)
    ]

    static func counts(for unit: IntervalUnit) -> ClosedRange<Int> {
        switch unit {
        case .days: 1...90
        case .weeks: 1...52
        case .months: 1...24
        }
    }

    /// Whole weeks counted in days read better as weeks, and mean the same.
    var simplified: ChoreInterval {
        guard unit == .days, count.isMultiple(of: 7) else { return self }
        return ChoreInterval(count: count / 7, unit: .weeks)
    }

    /// "Every 2 weeks".
    var title: String { ChorePhrase.interval(unit: unit, count: count) }

    var approximateDays: Double { unit.approximateDays(count: count) }

    func with(_ unit: IntervalUnit) -> ChoreInterval {
        let counts = Self.counts(for: unit)
        return ChoreInterval(count: min(max(count, counts.lowerBound), counts.upperBound), unit: unit)
    }
}
