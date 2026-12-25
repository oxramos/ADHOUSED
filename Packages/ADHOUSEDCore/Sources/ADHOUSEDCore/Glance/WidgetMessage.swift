import Foundation

/// What a widget says when there is nothing to check off.
struct WidgetMessage: Equatable, Sendable {
    let symbol: String
    /// Draws the symbol in a full ring: the day is taken care of.
    var isDayDone = false
    /// What part of the home this is about, when it isn't all of it: "Kitchen" or "Quick ones".
    var heading: String?
    var title: String
    var detail: String?
    /// Where a tap leads.
    let route: AppRoute
    /// Fills the sizes that have more room than the message needs.
    var more: WidgetMoreChores?
}

extension WidgetMessage {
    static let unavailable = WidgetMessage(
        symbol: "house",
        title: "Open ADHOUSED",
        detail: "Chores can't be read right now.",
        route: .today
    )

    static let noChores = WidgetMessage(
        symbol: "plus",
        title: "Add your first chore",
        detail: "Then it shows up here.",
        route: .addChore(text: nil)
    )

    static let chooseChore = WidgetMessage(
        symbol: "hand.tap",
        title: "Choose a chore",
        detail: "Touch and hold to pick one.",
        route: .today
    )

    static func onBreak(_ window: VacationBreakWindow, now: Date) -> WidgetMessage {
        WidgetMessage(
            symbol: window.iconSymbol,
            title: window.title == "Break" ? "On a break" : window.title,
            detail: "Chores are back \(ChorePhrase.moment(window.endDate, now: now)).",
            route: .breaks
        )
    }

    static func emptyRoom(_ room: RoomCategory) -> WidgetMessage {
        WidgetMessage(symbol: room.symbolName, title: "No chores here yet", detail: room.title, route: .room(room))
    }

    static func nothingDue(
        in heading: String?,
        afterFinishing doneCount: Int,
        next: WidgetChore?,
        more: WidgetMoreChores?
    ) -> WidgetMessage {
        WidgetMessage(
            symbol: "checkmark",
            isDayDone: true,
            heading: heading,
            title: doneCount > 0 ? "All done" : "Nothing due today",
            detail: next.map { "\($0.capitalizedNextTurn): \($0.title)" },
            route: .today,
            more: more
        )
    }
}
