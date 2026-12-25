import Foundation

/// A chore the way a widget draws it. Plain values, so nothing from the database ends up in a timeline.
struct WidgetChore: Identifiable, Equatable, Sendable {
    enum Progress: Equatable, Sendable {
        case open
        /// Checked off a moment ago: it keeps its place and offers "Undo".
        case justDone
        /// Done earlier today. Only a widget that always shows the same chore still has it.
        case doneToday
    }

    let id: UUID
    let title: String
    let iconSymbol: String
    let room: RoomCategory
    let minutes: Int
    /// 1 right after it was done, 0 when it's due.
    let freshness: Double
    let stage: FreshnessStage
    /// "Due today", "Ready since Tuesday", "Whenever you can" or "Due in 3 days".
    let due: String
    /// When its turn comes, also for a chore that was done today: "tomorrow", "on Saturday" or "on Jan 12".
    let nextTurn: String
    let isDue: Bool
    /// "Every 2 weeks".
    let schedule: String
    /// "Done 6 days ago".
    let lastDone: String
    let firstStep: String
    /// Whose turn it is, when it isn't the person using this phone.
    let ownerName: String?
    let progress: Progress

    var isDone: Bool { progress != .open }

    /// "Since Tuesday" instead of "Ready since Tuesday", for places with little room.
    var shortDue: String {
        let start = "Ready since "
        return due.hasPrefix(start) ? "Since \(due.dropFirst(start.count))" : due
    }

    /// "Tomorrow", for the start of a line.
    var capitalizedNextTurn: String { nextTurn.prefix(1).uppercased() + nextTurn.dropFirst() }

    /// "5 min".
    var duration: String { ChorePhrase.duration(minutes: minutes) }

    /// "5 min", or "5 min · Sam" when it's Sam's turn.
    var extent: String {
        [duration, ownerName].compactMap { $0 }.joined(separator: " · ")
    }

    /// The same facts as a sentence: "Due today, 5 minutes, Sam's turn".
    var spokenFacts: String {
        [due, ChorePhrase.spokenDuration(minutes: minutes), ownerName.map { "\($0)'s turn" }]
            .compactMap { $0 }
            .joined(separator: ", ")
    }
}

extension WidgetChore {
    @MainActor
    init(
        _ chore: ChoreTask,
        snapshot: TaskFreshnessSnapshot,
        progress: Progress = .open,
        in home: HomeRecords,
        now: Date
    ) {
        let isDone = progress != .open
        self.init(
            id: chore.id,
            title: chore.title,
            iconSymbol: chore.iconSymbol,
            room: chore.room,
            minutes: chore.estimatedMinutes,
            freshness: isDone ? 1 : snapshot.batteryFill.roundedForWidget,
            stage: isDone ? .fresh : snapshot.stage,
            due: isDone ? "Done today" : ChorePhrase.due(for: chore, freshness: snapshot, now: now),
            nextTurn: ChorePhrase.moment(snapshot.dueDate, now: now),
            isDue: !isDone && snapshot.isActionableToday,
            schedule: ChorePhrase.schedule(for: chore),
            lastDone: isDone ? "Done today" : ChorePhrase.lastDone(chore.lastCompletedAt, now: now),
            firstStep: chore.firstStep.trimmingCharacters(in: .whitespacesAndNewlines),
            ownerName: home.otherOwner(of: chore, at: now)?.displayName,
            progress: progress
        )
    }
}

extension Double {
    /// Rounds a freshness to steps the eye can tell apart, so a timeline doesn't fill up with entries that look alike.
    var roundedForWidget: Double { (self * 50).rounded() / 50 }
}
