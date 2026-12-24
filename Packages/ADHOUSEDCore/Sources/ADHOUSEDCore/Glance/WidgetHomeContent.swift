import Foundation

/// What the home freshness widget shows at one moment.
public struct WidgetHomeContent: Equatable, Sendable {
    enum State: Equatable, Sendable {
        /// The rooms that have chores, in the order the app lists them, and how fresh the whole home is.
        case rooms([WidgetRoom], freshness: Double)
        case message(WidgetMessage)
    }

    let state: State

    init(_ state: State) {
        self.state = state
    }
}

struct WidgetRoom: Identifiable, Equatable, Sendable {
    let room: RoomCategory
    /// Average freshness of the room's chores, 0...1.
    let freshness: Double
    let dueCount: Int

    var id: RoomCategory { room }

    var stage: FreshnessStage {
        switch freshness {
        case 0.66...: .fresh
        case 0.33..<0.66: .warming
        default: dueCount > 0 ? .needsAttentionNow : .dueToday
        }
    }

    /// "Entry" instead of "Entry & trash", for places with little room.
    var shortTitle: String { room.title.components(separatedBy: " & ")[0] }

    /// "2 due", "Fresh" or "Nothing due".
    var status: String { status(whenIdle: "Nothing due") }

    /// The same with "None due", for places with little room.
    var shortStatus: String { status(whenIdle: "None due") }

    private func status(whenIdle idle: String) -> String {
        if dueCount > 0 { return "\(dueCount) due" }
        return stage == .fresh ? "Fresh" : idle
    }

    var spokenStatus: String { Self.spokenStatus(freshness: freshness, dueCount: dueCount) }

    /// "2 chores due, 60% fresh".
    static func spokenStatus(freshness: Double, dueCount: Int) -> String {
        let due = dueCount > 0 ? "\(ChorePhrase.chores(dueCount)) due" : "nothing due"
        return "\(due), \(freshness.formatted(.percent.precision(.fractionLength(0)))) fresh"
    }
}
