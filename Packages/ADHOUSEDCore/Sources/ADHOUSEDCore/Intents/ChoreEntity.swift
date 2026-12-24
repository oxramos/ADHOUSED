import AppIntents
import CoreSpotlight
import Foundation
import SwiftData

/// A chore as Shortcuts, Siri, Spotlight and widget settings see it.
public struct ChoreEntity: IndexedEntity, Identifiable, Hashable, Sendable {
    public static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Chore")
    public static let defaultQuery = ChoreEntityQuery()

    public let id: String
    public let title: String
    public let roomTitle: String
    public let symbolName: String
    /// "dishwasher" for "Load the dishwasher", when no other chore could be meant by that.
    var spokenName: String?

    public init(id: String, title: String, roomTitle: String, symbolName: String) {
        self.id = id
        self.title = title
        self.roomTitle = roomTitle
        self.symbolName = symbolName
    }

    init(id: UUID, title: String, room: RoomCategory, iconSymbol: String) {
        self.init(
            id: id.uuidString,
            title: title,
            roomTitle: room.title,
            symbolName: ChoreIconCatalog.fallbackSystemSymbol(for: iconSymbol)
        )
    }

    @MainActor
    public init(_ chore: ChoreTask) {
        self.init(id: chore.id, title: chore.title, room: chore.room, iconSymbol: chore.iconSymbol)
    }

    init(_ chore: WidgetChore) {
        self.init(id: chore.id, title: chore.title, room: chore.room, iconSymbol: chore.iconSymbol)
    }

    init(_ timer: FocusTimerSession) {
        self.init(id: timer.taskID, title: timer.taskTitle, room: timer.room, iconSymbol: timer.iconSymbol)
    }

    public var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(title)",
            subtitle: "\(roomTitle)",
            image: .init(systemName: symbolName),
            synonyms: spokenName.map { ["\($0)"] } ?? []
        )
    }

    /// What Spotlight finds a chore by besides its name, which it takes from `displayRepresentation`.
    public var attributeSet: CSSearchableItemAttributeSet {
        let attributes = CSSearchableItemAttributeSet()
        attributes.keywords = [roomTitle, "chore", "chores"]
        return attributes
    }
}

public struct ChoreEntityQuery: EntityStringQuery {
    public init() {}

    @MainActor
    public func entities(for identifiers: [ChoreEntity.ID]) async throws -> [ChoreEntity] {
        let wanted = Set(identifiers)
        return try chores().filter { wanted.contains($0.id) }
    }

    /// Chores with every word in their name or their room. "The kitchen sink" finds "Scrub kitchen sink".
    @MainActor
    public func entities(matching string: String) async throws -> [ChoreEntity] {
        let words = string.split(whereSeparator: \.isWhitespace).filter { !SpokenName.isArticle($0) }
        return try chores().filter { chore in
            words.allSatisfy {
                chore.title.localizedStandardContains($0) || chore.roomTitle.localizedStandardContains($0)
            }
        }
    }

    @MainActor
    public func suggestedEntities() async throws -> [ChoreEntity] {
        try chores()
    }

    /// Every active chore. What's due comes first, so the one someone wants is usually at the top.
    @MainActor
    private func chores() throws -> [ChoreEntity] {
        let chores = FreshnessCalculator.sortedByUrgency(
            tasks: try IntentHome.open().fetch(FetchDescriptor<ChoreTask>()),
            forMemberID: ADHOUSEDPreferences.shared.activeMemberID
        )
        let spokenNames = SpokenName.names(for: chores.map(\.task.title))
        return zip(chores, spokenNames).map { chore, spokenName in
            var entity = ChoreEntity(chore.task)
            entity.spokenName = spokenName
            return entity
        }
    }
}
