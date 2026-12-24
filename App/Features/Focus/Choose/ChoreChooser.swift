import ADHOUSEDCore
import Foundation

/// Picks one chore at a time for someone who can't decide.
struct ChoreChooser {
    /// What can be suggested: chores that are due or open to pick up, or else the ones coming up.
    let candidates: [ChoreItem]
    private let isAheadOfTime: Bool
    private let home: HouseholdSnapshot
    private let wish: ChoreWish

    init(home: HouseholdSnapshot, wish: ChoreWish) {
        self.home = home
        self.wish = wish
        let waiting = home.dueForMe + home.openForMe
        isAheadOfTime = waiting.isEmpty
        candidates = waiting.isEmpty ? home.comingUpForMe : waiting
    }

    /// The next suggestion. Every chore gets a turn before one comes back.
    func next(after current: UUID?, passed: inout Set<UUID>) -> ChoreSuggestion? {
        if let fresh = suggestion(excluding: passed) { return fresh }
        passed = current.map { [$0] } ?? []
        if let other = suggestion(excluding: passed) { return other }
        passed = []
        var only = suggestion(excluding: passed)
        only?.note = "This is the only one right now."
        return only
    }

    private func suggestion(excluding passed: Set<UUID>) -> ChoreSuggestion? {
        let open = candidates.filter { !passed.contains($0.id) }
        let fitting = open.filter { wish.excess(of: $0.chore) == 0 }
        if isAheadOfTime {
            return suggest(fitting.first ?? open.first, note: "Nothing is due right now. This one is next.")
        }
        if let best = best(of: fitting) { return suggest(best) }

        let closest = open.min { wish.excess(of: $0.chore) < wish.excess(of: $1.chore) }
        let hadSome = candidates.contains { wish.excess(of: $0.chore) == 0 }
        return suggest(
            closest,
            note: hadSome
                ? "That's everything that fits. This is the next best."
                : "Nothing fits that right now. This is the next best."
        )
    }

    private func suggest(_ item: ChoreItem?, note: String? = nil) -> ChoreSuggestion? {
        item.map { ChoreSuggestion(choreID: $0.id, reason: reason(for: $0), note: note) }
    }

    private func best(of fitting: [ChoreItem]) -> ChoreItem? {
        let capacity = wish.energy.map { DailyCapacity(energy: $0, minutesAvailable: nil) }
        // Plenty of time is rare, so then the longer ones go first.
        let long = wish.time == .thirtyOrMore ? fitting.filter { $0.chore.estimatedMinutes > 15 } : []
        return home.bestChore(among: long, for: capacity) ?? home.bestChore(among: fitting, for: capacity)
    }

    // MARK: Reasons

    /// "Short, due today, and in the kitchen where you already are".
    private func reason(for item: ChoreItem) -> String {
        let room = item.chore.room
        let place = isWhereIAm(room) ? room.placePhrase.map { "\($0) where you already are" } : nil
        // Three reasons are enough, and the place says more than the effort.
        let effort = place == nil ? effort(of: item.chore) : nil
        let reasons = [length(of: item.chore), effort, timing(of: item), place].compactMap { $0 }
        let sentence = reasons.formatted(.list(type: .and))
        return sentence.prefix(1).uppercased() + sentence.dropFirst()
    }

    private func length(of chore: ChoreTask) -> String? {
        let minutes = chore.estimatedMinutes
        if minutes <= 5 { return "short" }
        guard let time = wish.time else { return nil }
        if let limit = time.limit { return minutes <= limit ? "doable in \(FocusTimerFormat.minutes(limit))" : nil }
        return minutes > 15 ? "a good one when there's time" : nil
    }

    private func effort(of chore: ChoreTask) -> String? {
        switch (wish.energy, chore.energyLevel) {
        case (.low, .lowSpoons): "easy"
        case (.high, .deepClean): "right for the energy you have"
        default: nil
        }
    }

    private func timing(of item: ChoreItem) -> String {
        if item.freshness.isOpenFlexiblePickup { return "good any time" }
        return ChorePhrase.due(for: item.chore, freshness: item.freshness, now: home.now).midSentence
    }

    /// Whether the last chore was in this room a short while ago.
    private func isWhereIAm(_ room: RoomCategory) -> Bool {
        let last = home.wins
            .prefix { home.now.timeIntervalSince($0.completedAt) < 3600 }
            .first { !home.isShared || $0.completedByMemberID == home.activeMember?.id }
        guard let last else { return false }
        return home.chores.contains { $0.id == last.taskID && $0.chore.room == room }
    }
}

private extension HouseholdSnapshot {
    /// Not due yet, soonest first. Leaves out what was done, skipped or put off today.
    var comingUpForMe: [ChoreItem] {
        chores
            .filter { item in
                let doneAt = item.chore.effectiveFreshnessAnchor
                let isDoneToday = doneAt.map { Calendar.current.isDate($0, inSameDayAs: now) } ?? false
                return isMine(item) && !item.isSettling && !item.freshness.isDeferredPastToday && !isDoneToday
            }
            .sorted { $0.freshness.dueDate < $1.freshness.dueDate }
    }
}

private extension RoomCategory {
    /// Only for rooms someone can be in. "Laundry" and "Entry & trash" aren't always places of their own.
    var placePhrase: String? {
        switch self {
        case .kitchen, .bathroom, .bedroom, .living: "in the \(title.lowercased())"
        case .laundry, .petsAndPlants, .entryAndTrash, .general: nil
        }
    }
}
