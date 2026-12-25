import Foundation
import SwiftData

public enum PauseScope: Sendable {
    case singleTask(UUID)
    case entireHousehold
}

/// Every change to a chore goes through here. An action saves the change, or takes it back and throws. Then widgets,
/// reminders and the other iPhones in a shared home catch up.
@MainActor
public enum TaskActionService {
    /// How long a widget keeps a finished chore in place with an Undo button.
    public static let widgetUndoGraceSeconds: TimeInterval = 8.0

    /// Reminders and Live Activities catching up with the latest change. App Intents wait for it, because the system
    /// may suspend the app as soon as an intent returns. Sync doesn't need that, it asks the system for time itself.
    public static var followUp: Task<Void, Never>? { FollowUp.latest }

    /// Lets everything else catch up after a change that was made and saved somewhere else.
    public static func awaitableReconcileAndReloadWidgets(in context: ModelContext, now: Date = .now) {
        FollowUp.start(in: context, now: now, sharesChange: true)
    }

    // MARK: Pieces the actions share

    /// Makes a change and saves it, or takes it back so the screen never shows something that wasn't kept.
    ///
    /// Edits that were still waiting to be saved are saved first. Otherwise they would be taken back too.
    static func save(in context: ModelContext, _ change: () throws -> Void) throws {
        try context.save()
        do {
            try change()
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    static func chore(_ id: UUID, in context: ModelContext) throws -> ChoreTask? {
        try context.fetch(FetchDescriptor<ChoreTask>(predicate: #Predicate { $0.id == id })).first
    }

    static func home(in context: ModelContext) throws -> Household? {
        try context.fetch(FetchDescriptor<Household>(sortBy: [SortDescriptor(\.createdAt)])).first
    }

    static func people(in context: ModelContext) throws -> [HouseholdMember] {
        try context.fetch(FetchDescriptor<HouseholdMember>(sortBy: [SortDescriptor(\.sortOrder)]))
    }
}

extension Household {
    static let usualDayStart = 8 * 60 + 30
    static let usualDayEnd = 21 * 60 + 30
}
