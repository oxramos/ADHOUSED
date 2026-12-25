import Foundation

/// The chores a widget shows at one moment, in the order to do them.
struct WidgetChoreList: Equatable, Sendable {
    /// "Today", "Quick ones", "Kitchen" or "Whenever you can".
    let heading: String
    /// What's up next comes first. A chore that was just checked off keeps its place while it can be undone.
    let chores: [WidgetChore]
    let leftCount: Int
    let leftMinutes: Int
    /// Share of the day's chores already done, 0...1. `nil` for chores that don't belong to a day.
    let progress: Double?
    /// Fills the sizes that have more room than there are chores due.
    let more: WidgetMoreChores?
    /// When paused reminders start again: "at 6:00 PM" or "tomorrow".
    let remindersReturn: String?

    var isDueToday: Bool { progress != nil }

    /// "3 left, about 14 min", or "3 open" when they can wait.
    var summary: String {
        guard leftCount > 0 else { return "All done" }
        guard isDueToday else { return "\(leftCount) open" }
        return "\(leftCount) left, about \(ChorePhrase.duration(minutes: leftMinutes))"
    }

    var spokenSummary: String {
        guard isDueToday, leftCount > 0 else { return summary }
        return "\(leftCount) left, about \(ChorePhrase.spokenDuration(minutes: leftMinutes))"
    }
}

/// Chores that can wait, offered below what's due.
struct WidgetMoreChores: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case whenAble
        case comingUp

        var heading: String {
            switch self {
            case .whenAble: "Whenever you can"
            case .comingUp: "Coming up"
            }
        }
    }

    let kind: Kind
    let chores: [WidgetChore]
}
