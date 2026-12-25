import ADHOUSEDCore
import Foundation

/// What the moment after a chore shows. Worked out once, so nothing changes while someone reads it.
struct FinishedTimer {
    /// The timer as it was, in case the win is taken back.
    let timer: FocusTimerSession
    let isPartial: Bool
    let endedAt: Date
    let secondsSpent: Int
    /// How many wins the person has today, this one included.
    let winsToday: Int
    let nextChoreID: UUID?
    /// Whether more is due, but not for today according to the check-in.
    let leavesSomeForLater: Bool

    /// Call this before the chore is marked done: `home` still shows it as due.
    init(
        _ timer: FocusTimerSession,
        of chore: ChoreTask,
        isPartial: Bool,
        in home: HouseholdSnapshot,
        now: Date = .now,
        calendar: Calendar = .current
    ) {
        self.timer = timer
        self.isPartial = isPartial
        endedAt = now
        secondsSpent = timer.activeSeconds(at: now)
        let startOfToday = calendar.startOfDay(for: now)
        winsToday = 1 + home.wins
            .prefix { $0.completedAt >= startOfToday }
            .count { !home.isShared || $0.completedByMemberID == home.activeMember?.id }
        nextChoreID = NextChore.pick(after: chore, from: home)?.id
        leavesSomeForLater = nextChoreID == nil && home.dueForMe.contains { $0.id != chore.id }
    }

    /// Whether the win is in the history. It leaves again when someone takes it back.
    func isRecorded(in home: HouseholdSnapshot) -> Bool {
        home.wins.prefix { $0.completedAt >= endedAt }.contains { $0.taskID == timer.taskID }
    }
}
