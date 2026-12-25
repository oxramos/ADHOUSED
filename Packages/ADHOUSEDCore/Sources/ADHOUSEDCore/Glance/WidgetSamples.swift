import Foundation

// Made-up chores for the widget gallery, for placeholders and for the previews in Settings. A widget that someone has
// added never shows them as their own.

public extension WidgetChoresContent {
    static let sample = WidgetChoresContent(.chores(WidgetChoreList(
        heading: "Today",
        chores: [.dishwasher, .counters, .trash],
        leftCount: 3,
        leftMinutes: 14,
        progress: 0.4,
        more: WidgetMoreChores(kind: .comingUp, chores: [.plants, .sheets]),
        remindersReturn: nil
    )))
}

public extension WidgetHomeContent {
    static let sample = WidgetHomeContent(.rooms(
        [
            WidgetRoom(room: .kitchen, freshness: 0.42, dueCount: 2),
            WidgetRoom(room: .bathroom, freshness: 0.86, dueCount: 0),
            WidgetRoom(room: .bedroom, freshness: 0.7, dueCount: 0),
            WidgetRoom(room: .living, freshness: 0.58, dueCount: 0)
        ],
        freshness: 0.64
    ))
}

private extension WidgetChore {
    static let dishwasher = sample(
        1, "Load the dishwasher", icon: "dishwasher.fill", room: .kitchen, minutes: 5, firstStep: "Open the door"
    )
    static let counters = sample(2, "Wipe the counters", icon: "sparkles", room: .kitchen, minutes: 4)
    static let trash = sample(3, "Take out the trash", icon: "trash.fill", room: .entryAndTrash, minutes: 5)
    static let plants = sample(
        4, "Water the plants", icon: "leaf.fill", room: .petsAndPlants, minutes: 10,
        nextTurn: "tomorrow", freshness: 0.2
    )
    static let sheets = sample(
        5, "Change the sheets", icon: "bed.double.fill", room: .bedroom, minutes: 15,
        nextTurn: "on Saturday", freshness: 0.6
    )

    /// - Parameter nextTurn: `nil` for a chore that's due today.
    static func sample(
        _ number: UInt8,
        _ title: String,
        icon: String,
        room: RoomCategory,
        minutes: Int,
        nextTurn: String? = nil,
        freshness: Double = 0,
        firstStep: String = ""
    ) -> WidgetChore {
        WidgetChore(
            // The same every time, so that a sample widget has nothing to animate.
            id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, number)),
            title: title,
            iconSymbol: icon,
            room: room,
            minutes: minutes,
            freshness: freshness,
            stage: nextTurn == nil ? .dueToday : (freshness > 0.32 ? .fresh : .warming),
            due: nextTurn.map { "Due \($0)" } ?? "Due today",
            nextTurn: nextTurn ?? "tomorrow",
            isDue: nextTurn == nil,
            schedule: "Every day",
            lastDone: "Done yesterday",
            firstStep: firstStep,
            ownerName: nil,
            progress: .open
        )
    }
}
