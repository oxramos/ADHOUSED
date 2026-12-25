import Foundation

/// What today's Live Activity says. The app works it out, and the widget extension only draws it.
public struct TodayActivityState: Codable, Hashable, Sendable {
    struct Chore: Codable, Hashable, Identifiable, Sendable {
        let id: UUID
        let title: String
        let iconSymbol: String
        let room: RoomCategory
        let minutes: Int
        /// How long the timer is going to run when it's started from here.
        let timerMinutes: Int
        let fill: Double
        let stage: FreshnessStage
        let firstStep: String?
    }

    struct FinishedChore: Codable, Hashable, Sendable {
        let id: UUID
        let title: String
        /// Undo is offered until then. The activity's stale date matches, so the offer disappears on time.
        let undoUntil: Date
    }

    /// The one to do now, or `nil` once everything is done.
    var chore: Chore?
    var remainingCount: Int
    var doneCount: Int
    var justFinished: FinishedChore?
    /// Reminders for the whole home rest until then.
    var pausedUntil: Date?
    /// Everything that is left was put off until then.
    var waitingUntil: Date?
    /// The chore's timer has a Live Activity of its own, so this one steps back.
    var isOnTimer = false
    public internal(set) var look: LiveActivityLook
}

extension TodayActivityState {
    enum Phase: Equatable {
        case chore(Chore, undo: FinishedChore?)
        case paused(until: Date)
        case waiting(Chore, until: Date, undo: FinishedChore?)
        case allDone(undo: FinishedChore?)
        /// The daytime hours ended with chores left.
        case dayOver

        /// What was done a moment ago and can still be taken back.
        var undo: FinishedChore? {
            switch self {
            case .chore(_, let undo), .waiting(_, _, let undo), .allDone(let undo): undo
            case .paused, .dayOver: nil
            }
        }

        /// Whether there is anything left to count. What wasn't done by the end of the day waits until tomorrow.
        var hasChoresLeft: Bool {
            switch self {
            case .chore, .paused, .waiting: true
            case .allDone, .dayOver: false
            }
        }
    }

    /// The app isn't running most of the time. What the activity says therefore has to come true by itself at its stale
    /// date: the offer to undo ends, a pause is over, or the day is.
    func phase(isStale: Bool) -> Phase {
        guard let chore else { return .allDone(undo: isStale ? nil : justFinished) }
        if let pausedUntil { return isStale ? .chore(chore, undo: nil) : .paused(until: pausedUntil) }
        if let waitingUntil {
            // Undo stays on offer until the chores are back, because nothing else on the screen needs the room.
            return isStale ? .chore(chore, undo: nil) : .waiting(chore, until: waitingUntil, undo: justFinished)
        }
        if isStale && justFinished == nil { return .dayOver }
        return .chore(chore, undo: isStale ? nil : justFinished)
    }

    var totalCount: Int { doneCount + remainingCount }

    /// Where a tap leads.
    func route(isStale: Bool) -> AppRoute {
        switch phase(isStale: isStale) {
        case .chore(let chore, _), .waiting(let chore, _, _): .chore(chore.id)
        case .paused, .allDone, .dayOver: .today
        }
    }

    public func url(isStale: Bool) -> URL { route(isStale: isStale).url }
}
