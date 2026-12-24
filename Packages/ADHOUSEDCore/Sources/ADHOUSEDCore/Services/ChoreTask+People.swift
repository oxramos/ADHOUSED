import Foundation

extension ChoreTask {
    /// Whose turn comes after someone did the chore. Turns go in order, but nobody who just did it is next.
    func turnIndex(after index: Int, doneBy memberID: UUID?) -> Int {
        let people = assignedMemberIDs
        guard assignmentMode == .alternating, people.count > 1 else { return index }
        let current = ((index % people.count) + people.count) % people.count
        let order = (1...people.count).map { (current + $0) % people.count }
        return order.first { people[$0] != memberID } ?? order[0]
    }

    /// Takes people who don't live here anymore out of this chore. If it was the turn of one of them, the next person
    /// who does live here takes over. Returns whether anything changed.
    func dropPeople(notIn livingHere: Set<UUID>) -> Bool {
        var changed = false
        if let person = claimedByMemberID, !livingHere.contains(person) {
            release()
            changed = true
        }

        let before = assignedMemberIDs
        let after = before.filter(livingHere.contains)
        guard after.count != before.count else { return changed }

        let current = ((currentTurnIndex % before.count) + before.count) % before.count
        let next = (before[current...] + before[..<current]).first(where: livingHere.contains)
        assignedMemberIDs = after
        currentTurnIndex = next.flatMap(after.firstIndex(of:)) ?? 0
        switch after.count {
        case 0: assignmentMode = .anyone
        case 1 where assignmentMode == .alternating: assignmentMode = .assigned
        default: break
        }
        return true
    }
}
