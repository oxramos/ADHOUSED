import Foundation

/// What a chores widget shows at one moment.
public struct WidgetChoresContent: Equatable, Sendable {
    enum State: Equatable, Sendable {
        case chores(WidgetChoreList)
        /// The same chore all the time, due or not.
        case oneChore(WidgetChore)
        case message(WidgetMessage)
    }

    let state: State

    init(_ state: State) {
        self.state = state
    }

    /// Where a tap leads that doesn't land on something more specific.
    /// Small sizes only show one chore, so there it opens that chore.
    func route(showsOneChore: Bool) -> AppRoute {
        switch state {
        case .chores(let list): showsOneChore ? list.chores.first.map { .chore($0.id) } ?? .today : .today
        case .oneChore(let chore): .chore(chore.id)
        case .message(let message): message.route
        }
    }
}
