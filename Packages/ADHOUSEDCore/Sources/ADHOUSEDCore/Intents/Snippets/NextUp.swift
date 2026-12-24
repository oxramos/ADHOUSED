import Foundation
import SwiftData

/// What Siri says and shows about the home: the running timer, or else the next chore, or why there is none.
/// Plain values, so nothing from the database ends up in a snippet.
struct NextUp: Sendable {
    enum State: Sendable {
        case timer(FocusTimerSession)
        /// With the length of the timer that's offered for it.
        case chore(WidgetChore, timerMinutes: Int)
        case message(WidgetMessage)
    }

    let state: State
    /// Chores that are due today and still open. `nil` on a break, when they can all wait.
    let leftCount: Int?
    /// The chore this person finished less than a minute ago, which can still be taken back.
    let justDone: ChoreEntity?
    /// When all of this was read.
    let date: Date

    /// The chore with the timer, or else the one that's next.
    var chore: ChoreEntity? {
        switch state {
        case .timer(let timer): ChoreEntity(timer)
        case .chore(let chore, _): ChoreEntity(chore)
        case .message: nil
        }
    }
}

// MARK: - Reading the home

extension NextUp {
    @MainActor
    static func current(now: Date = .now) throws -> NextUp {
        let home = try HomeRecords(in: IntentHome.open())
        return try home.afterBreaks(at: now) {
            let picks = ChoresForToday(in: home, now: now)
            let isOnBreak = ADHOUSEDPreferences.shared.activeVacationBreak(at: now) != nil
            return NextUp(
                state: try state(of: home, picks: picks, now: now),
                leftCount: isOnBreak ? nil : picks.due.count,
                justDone: try justDone(in: home, now: now),
                date: now
            )
        }
    }

    @MainActor
    private static func state(of home: HomeRecords, picks: ChoresForToday, now: Date) throws -> State {
        func value(_ item: ChoresForToday.Item) -> WidgetChore {
            WidgetChore(item.task, snapshot: item.snapshot, in: home, now: now)
        }

        if let timer = FocusTimerController.shared.session { return .timer(timer) }
        if home.chores.isEmpty { return .message(.nothingToTellYet) }
        if let window = ADHOUSEDPreferences.shared.activeVacationBreak(at: now) {
            var message = WidgetMessage.onBreak(window, now: now)
            // The name of the break, like "Trip", wouldn't be an answer.
            message.title = "You're on a break"
            return .message(message)
        }
        if let next = picks.due.first ?? picks.whenAble.first {
            return .chore(value(next), timerMinutes: next.task.suggestedTimerMinutes)
        }

        let startOfDay = Calendar.current.startOfDay(for: now)
        let doneToday = try home.context.fetchCount(
            FetchDescriptor<CompletionRecord>(predicate: #Predicate { $0.completedAt >= startOfDay })
        )
        return .message(.nothingDue(
            in: nil,
            afterFinishing: doneToday,
            next: picks.comingUp.first.map(value),
            more: nil
        ))
    }

    @MainActor
    private static func justDone(in home: HomeRecords, now: Date) throws -> ChoreEntity? {
        let since = now.addingTimeInterval(-60)
        let latest = try home.context.fetch(FetchDescriptor<CompletionRecord>(
            predicate: #Predicate { $0.completedAt > since },
            sortBy: [SortDescriptor(\.completedAt, order: .reverse)]
        )).first
        guard let latest, !latest.isPartial,
              [nil, home.activeMember?.id].contains(latest.completedByMemberID) else { return nil }
        return home.chores.first { $0.id == latest.taskID }.map(ChoreEntity.init)
    }
}

private extension WidgetMessage {
    static let nothingToTellYet = WidgetMessage(
        symbol: "plus",
        title: "No chores yet",
        detail: "Add your first one, and ADHOUSED tells you when it's due.",
        route: .addChore(text: nil)
    )
}

// MARK: - Telling

extension NextUp {
    /// The whole answer, for when nobody is looking at a screen.
    var spoken: String {
        switch state {
        case .timer(let timer):
            let status = if timer.isTimeUp(at: date) {
                "Time's up for \(timer.taskTitle)."
            } else if timer.isPaused {
                "The timer for \(timer.taskTitle) is paused, with \(timeLeft(on: timer)) left."
            } else {
                "The timer for \(timer.taskTitle) is running, with \(timeLeft(on: timer)) left."
            }
            return [status, timer.nextStep.map { "Now: \($0.endingSentence)" }].spoken

        case .chore(let chore, _):
            let title = chore.title.endingSentence
            return [
                chore.isDue ? "Next up: \(title)" : "Nothing is due. If you feel like it: \(title)",
                "It takes about \(ChorePhrase.spokenDuration(minutes: chore.minutes)).",
                chore.firstStep.isEmpty ? nil : "Start with: \(chore.firstStep.endingSentence)"
            ].spoken

        case .message(let message):
            return [message.title.endingSentence, message.detail?.endingSentence].spoken
        }
    }

    /// A few words that go with the snippet, which has the rest.
    var summary: String {
        switch state {
        case .timer(let timer) where timer.isTimeUp(at: date): "Time's up."
        case .timer(let timer): timer.isPaused ? "Your timer is paused." : "Your timer is running."
        case .chore(let chore, _) where chore.isDue: "Here's what's next."
        case .chore: "Nothing is due. Here's one for whenever you can."
        case .message(let message): message.title.endingSentence
        }
    }

    /// "2 chores left today."
    var rest: String {
        guard let leftCount else { return "Everything else can wait until your break is over." }
        return leftCount == 0 ? "That was everything for today." : "\(ChorePhrase.chores(leftCount)) left today."
    }

    private func timeLeft(on timer: FocusTimerSession) -> String {
        FocusTimerFormat.minutes(max(1, Int((timer.remaining(at: date) / 60).rounded(.up))))
    }
}

private extension [String?] {
    var spoken: String { compactMap { $0 }.joined(separator: " ") }
}

extension String {
    /// With a period, unless there already is something like it. For names and steps people typed themselves.
    var endingSentence: String {
        last.map { ".!?…".contains($0) } == true ? self : self + "."
    }
}
