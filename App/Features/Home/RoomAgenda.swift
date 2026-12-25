import ADHOUSEDCore
import Foundation

/// A room's chores, split the way its screen shows them.
struct RoomAgenda {
    let due: [ChoreItem]
    let whenAble: [ChoreItem]
    /// The next one to come up first.
    let notDueYet: [ChoreItem]

    init(_ chores: [ChoreItem]) {
        due = chores.filter(\.belongsWithDue)
        let rest = chores.filter { !$0.belongsWithDue }
        whenAble = rest.filter(\.freshness.isOpenFlexiblePickup)
        notDueYet = rest
            .filter { !$0.freshness.isOpenFlexiblePickup }
            .sorted { $0.freshness.dueDate < $1.freshness.dueDate }
    }

    private var remaining: [ChoreItem] { due.filter { !$0.isSettling } }

    /// "3 due, about 20 minutes", or when something comes up next.
    func sentence(now: Date, calendar: Calendar = .current) -> String {
        if !remaining.isEmpty {
            let minutes = remaining.reduce(0) { $0 + max(1, $1.chore.estimatedMinutes) }
            return "\(remaining.count) due, about \(ChorePhrase.roughDuration(minutes: minutes))"
        }
        if let next = notDueYet.first {
            return "Nothing due. Next up \(ChorePhrase.moment(next.freshness.dueDate, now: now, calendar: calendar))."
        }
        return "Nothing due right now."
    }

    /// The most pressing chore that is this person's to do.
    func firstChore(for memberID: UUID?, at now: Date) -> ChoreTask? {
        remaining.first { $0.chore.isActionable(forMemberID: memberID, at: now) }?.chore
    }
}
