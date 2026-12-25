import ADHOUSEDCore

/// What someone has to give right now. Leaving both open is fine.
struct ChoreWish: Equatable {
    var time: SpareTime?
    var energy: DailyCapacity.Energy?

    /// How much more a chore asks for than there is. Zero when it fits.
    func excess(of chore: ChoreTask) -> Int {
        let minutes = (time?.limit).map { max(0, chore.estimatedMinutes - $0) } ?? 0
        let effort = energy.map { max(0, chore.energyLevel.step - $0.step) } ?? 0
        // One step more effort weighs as much as ten more minutes.
        return minutes + effort * 10
    }
}

private extension EnergyLevel {
    var step: Int {
        switch self {
        case .lowSpoons: 0
        case .steady: 1
        case .deepClean: 2
        }
    }
}

private extension DailyCapacity.Energy {
    var step: Int {
        switch self {
        case .low: 0
        case .medium: 1
        case .high: 2
        }
    }
}
