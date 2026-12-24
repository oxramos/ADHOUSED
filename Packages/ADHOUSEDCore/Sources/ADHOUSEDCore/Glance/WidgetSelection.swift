import Foundation

/// Which chores a widget shows.
public struct WidgetSelection: Hashable, Sendable {
    enum Scope: Hashable, Sendable {
        case dueToday
        case quickOnes
        case room(RoomCategory)
        /// Always the same chore, due or not. `nil` until someone picks it.
        case oneChore(UUID?)
    }

    let scope: Scope
    /// Leaves out what is someone else's to do.
    let onlyMine: Bool

    init(_ scope: Scope, onlyMine: Bool = true) {
        self.scope = scope
        self.onlyMine = onlyMine
    }

    /// The settings someone chose for a chores widget on their Home Screen.
    public init(_ configuration: ADHOUSEDWidgetConfigIntent) {
        let scope: Scope = switch configuration.displayMode {
        case .topDueQueue: .dueToday
        case .lowSpoonsQuickWins: .quickOnes
        case .roomFilter: .room(configuration.roomFilter.roomCategory)
        case .pinnedChore: .oneChore(configuration.pinnedChore.flatMap { UUID(uuidString: $0.id) })
        }
        self.init(scope, onlyMine: configuration.onlyMyActionableTasks)
    }

    var heading: String {
        switch scope {
        case .dueToday, .oneChore: "Today"
        case .quickOnes: "Quick ones"
        case .room(let room): room.title
        }
    }

    func includes(_ chore: ChoreTask) -> Bool {
        switch scope {
        case .dueToday: true
        case .quickOnes: chore.isQuickLowSpoonWin
        case .room(let room): chore.room == room
        case .oneChore(let id): chore.id == id
        }
    }
}
