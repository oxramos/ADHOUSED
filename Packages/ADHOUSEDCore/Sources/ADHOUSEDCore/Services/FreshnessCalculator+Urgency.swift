import Foundation

/// Looking at several chores at once.
public extension FreshnessCalculator {
    /// Active chores with their freshness, most pressing first.
    static func sortedByUrgency(
        tasks: [ChoreTask],
        forMemberID memberID: UUID?,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)] {
        let pairs = tasks
            .filter { !$0.isArchived }
            .map { (task: $0, snapshot: snapshot(for: $0, now: now, calendar: calendar)) }
        return sortedByUrgency(pairs, forMemberID: memberID, now: now)
    }

    static func sortedByUrgency(
        _ pairs: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)],
        forMemberID memberID: UUID?,
        now: Date = .now
    ) -> [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)] {
        pairs
            .map { (pair: $0, key: UrgencyKey(task: $0.task, snapshot: $0.snapshot, memberID: memberID, now: now)) }
            .sorted { $0.key < $1.key }
            .map(\.pair)
    }

    /// How fresh a room is on average, from 0 to 1, and how many of its chores are due.
    static func roomHealth(
        room: RoomCategory,
        tasks: [ChoreTask],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> (averageFill: Double, dueCount: Int, totalCount: Int) {
        let snapshots = tasks
            .filter { !$0.isArchived && $0.room == room }
            .map { snapshot(for: $0, now: now, calendar: calendar) }
        guard !snapshots.isEmpty else { return (1, 0, 0) }
        let average = snapshots.map(\.batteryFill).reduce(0, +) / Double(snapshots.count)
        return (average, snapshots.filter(\.isActionableToday).count, snapshots.count)
    }
}

/// Reads each chore once and compares plain values, so sorting is fast and equal chores never swap places.
private struct UrgencyKey: Comparable {
    /// Chores just finished from a widget stay on top while they can be undone.
    let isSettled: Int
    let isNotDue: Int
    let isForSomeoneElse: Int
    let stage: FreshnessStage
    let freshness: Int
    let minutes: Int
    let title: String
    let id: UUID

    init(task: ChoreTask, snapshot: TaskFreshnessSnapshot, memberID: UUID?, now: Date) {
        isSettled = task.hasActiveUndoGraceWindow(at: now) ? 0 : 1
        isNotDue = snapshot.isActionableToday ? 0 : 1
        isForSomeoneElse = snapshot.isActionableToday && !task.isActionable(forMemberID: memberID, at: now) ? 1 : 0
        stage = snapshot.stage
        freshness = Int((max(-1000, min(1000, snapshot.rawFreshnessRatio)) * 1000).rounded())
        minutes = task.estimatedMinutes
        title = task.title
        id = task.id
    }

    static func < (lhs: UrgencyKey, rhs: UrgencyKey) -> Bool {
        let left = (lhs.isSettled, lhs.isNotDue, lhs.isForSomeoneElse, lhs.stage, lhs.freshness, lhs.minutes)
        let right = (rhs.isSettled, rhs.isNotDue, rhs.isForSomeoneElse, rhs.stage, rhs.freshness, rhs.minutes)
        if left != right { return left < right }
        return lhs.title == rhs.title ? lhs.id.uuidString < rhs.id.uuidString : lhs.title < rhs.title
    }
}
