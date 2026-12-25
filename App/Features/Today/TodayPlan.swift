import ADHOUSEDCore
import Foundation

/// What goes where on Today. It's worked out in one go, so the parts of the screen never disagree.
struct TodayPlan {
    /// What someone else has to do today.
    struct PersonDay: Identifiable {
        /// `nil` when it's nobody who still lives here.
        let person: HouseholdMember?
        let items: [ChoreItem]

        var id: UUID? { person?.id }
    }

    /// The one on the big card.
    let upNext: ChoreItem?
    /// Whether the card shows a chore from tomorrow.
    let isAhead: Bool
    let alsoToday: [ChoreItem]
    let others: [PersonDay]
    let savedForLater: [ChoreItem]
    let whenever: [ChoreItem]
    let done: [DoneItem]

    /// - Parameters:
    ///   - shownID: The chore on the card right now. It stays there until it has shown its check mark.
    ///   - timedID: The chore a timer is running for.
    ///   - aheadID: The chore someone picked from tomorrow.
    init(home: HouseholdSnapshot, filter: ChoreFilter, shownID: UUID?, timedID: UUID?, aheadID: UUID?) {
        let ahead = home.chores.first { $0.id == aheadID && ($0.isSettling || !$0.isDone(on: home.now)) }
        let card = Self.dueChore(in: home, shownID: shownID, timedID: timedID) ?? ahead
        upNext = card
        isAhead = card.map { $0.id == aheadID && !$0.freshness.isActionableToday } ?? false

        // A chore keeps its place while it shows its check mark, also when it's in someone else's list.
        let isShared = home.isShared && !filter.includesEveryone
        let finishedForOthers = home.dueToday.filter { isShared && $0.isSettling && home.isAssignedToSomeoneElse($0) }
        let finishedIDs = Set(finishedForOthers.map(\.id))
        // Whatever isn't due but was just finished shows its check mark where it is, below.
        alsoToday = home.dueToday.filter {
            $0.id != card?.id && $0.freshness.isActionableToday && !finishedIDs.contains($0.id)
        }
        others = Self.byPerson(home.dueForOthers + finishedForOthers, in: home)
        savedForLater = home.savedForLater
        whenever = home.chores
            .filter { $0.freshness.isOpenFlexiblePickup && filter.matches($0.chore) }
            .sorted { Self.wheneverOrder($0, in: home) < Self.wheneverOrder($1, in: home) }
        done = home.doneToday.filter { item in
            item.chore.map(filter.matches) ?? (filter.room == nil && !filter.quickOnly)
        }
    }

    /// Changes whenever a chore comes, goes or moves, which is when the list animates.
    var arrangement: [[UUID]] {
        let today = [upNext.map { [$0.id] } ?? [], alsoToday.map(\.id)]
        let later = [savedForLater.map(\.id), whenever.map(\.id), done.map(\.id)]
        return today + others.map { $0.items.map(\.id) } + later
    }

    // MARK: - Pieces

    private static func dueChore(in home: HouseholdSnapshot, shownID: UUID?, timedID: UUID?) -> ChoreItem? {
        // What someone is in the middle of comes first.
        if let timedID, let timed = home.remaining.first(where: { $0.id == timedID }) { return timed }
        // The snapshot suggests whatever was just finished, so it can show its check mark. Only when it was finished
        // from the card does that belong on the card.
        if let next = home.upNext, !next.isSettling || next.id == shownID { return next }
        return home.dueToday.first { $0.id == shownID } ?? home.remaining.first
    }

    private static func byPerson(_ items: [ChoreItem], in home: HouseholdSnapshot) -> [PersonDay] {
        let groups = Dictionary(grouping: items) { home.member($0.chore.responsibleMemberID(at: home.now))?.id }
        let people: [HouseholdMember?] = home.members + [nil]
        return people.compactMap { person in
            groups[person?.id].map { PersonDay(person: person, items: $0) }
        }
    }

    /// Mine first, then what's open to anyone, then other people's. The quickest of each come first.
    private static func wheneverOrder(_ item: ChoreItem, in home: HouseholdSnapshot) -> (Int, Int, String) {
        let owner = item.chore.responsibleMemberID(at: home.now)
        let rank = owner == nil ? 1 : (owner == home.activeMember?.id ? 0 : 2)
        return (rank, item.chore.estimatedMinutes, item.chore.title)
    }
}

extension ChoreFilter {
    /// Whether a chore is in the chosen room and quick enough. Whose it is doesn't matter here.
    func matches(_ chore: ChoreTask) -> Bool {
        (room == nil || chore.room == room) && (!quickOnly || chore.isQuickLowSpoonWin)
    }
}

private extension ChoreItem {
    func isDone(on day: Date) -> Bool {
        chore.lastCompletedAt.map { Calendar.current.isDate($0, inSameDayAs: day) } ?? false
    }
}

private extension HouseholdSnapshot {
    /// Only for chores that always belong to the same person. Whose turn it is changes when a chore is finished.
    func isAssignedToSomeoneElse(_ item: ChoreItem) -> Bool {
        item.chore.assignmentMode == .assigned && !isMine(item)
    }
}
