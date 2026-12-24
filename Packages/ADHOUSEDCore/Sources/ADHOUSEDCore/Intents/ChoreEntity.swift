import AppIntents
import Foundation
import SwiftData

/// A chore as Shortcuts, Siri, Spotlight and widget settings see it.
public struct ChoreEntity: AppEntity, Identifiable, Sendable {
    public static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Chore")
    public static let defaultQuery = ChoreEntityQuery()

    public let id: String
    public let title: String
    public let roomTitle: String
    public let symbolName: String

    public init(id: String, title: String, roomTitle: String, symbolName: String) {
        self.id = id
        self.title = title
        self.roomTitle = roomTitle
        self.symbolName = symbolName
    }

    @MainActor
    public init(_ chore: ChoreTask) {
        self.init(
            id: chore.id.uuidString,
            title: chore.title,
            roomTitle: chore.room.title,
            symbolName: ChoreIconCatalog.fallbackSystemSymbol(for: chore.iconSymbol)
        )
    }

    public var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(title)",
            subtitle: "\(roomTitle)",
            image: .init(systemName: symbolName)
        )
    }
}

public struct ChoreEntityQuery: EntityStringQuery {
    public init() {}

    @MainActor
    public func entities(for identifiers: [ChoreEntity.ID]) async throws -> [ChoreEntity] {
        let wanted = Set(identifiers)
        return try activeChores().filter { wanted.contains($0.id.uuidString) }.map(ChoreEntity.init)
    }

    @MainActor
    public func entities(matching string: String) async throws -> [ChoreEntity] {
        try activeChores().filter { $0.title.localizedStandardContains(string) }.map(ChoreEntity.init)
    }

    /// What's due comes first, so the chore someone wants is usually at the top.
    @MainActor
    public func suggestedEntities() async throws -> [ChoreEntity] {
        try activeChores().map(ChoreEntity.init)
    }

    @MainActor
    private func activeChores() throws -> [ChoreTask] {
        let context = try IntentHome.open()
        return FreshnessCalculator.sortedByUrgency(
            tasks: try context.fetch(FetchDescriptor<ChoreTask>()),
            forMemberID: ADHOUSEDPreferences.shared.activeMemberID
        ).map(\.task)
    }
}
