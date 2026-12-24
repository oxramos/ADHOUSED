import AppIntents
import Foundation
import SwiftData

public struct ADHOUSEDCoreIntentsPackage: AppIntentsPackage {
    public init() {}
}

/// Buttons in widgets, Live Activities and alarms run in the app's process through this protocol, so there is one
/// database connection and Live Activities can be started and updated.
#if os(iOS)
public typealias ChoreActionIntentProtocol = LiveActivityIntent
#else
public typealias ChoreActionIntentProtocol = AppIntent
#endif

public enum ChoreIntentError: Error, CustomLocalizedStringResourceConvertible {
    case homeUnavailable
    case choreNotFound
    case nothingToDo

    public var localizedStringResource: LocalizedStringResource {
        switch self {
        case .homeUnavailable: "Your chores can't be read right now. Open ADHOUSED and try again."
        case .choreNotFound: "That chore isn't in ADHOUSED anymore."
        case .nothingToDo: "Nothing is due right now."
        }
    }
}

/// The household as an intent should see it.
@MainActor
enum IntentHome {
    /// Opens the shared database after picking up settings and timers changed by other processes.
    /// Throws instead of writing into the empty stand-in used when the database can't be read.
    static func open() throws -> ModelContext {
        let store = SharedStore.shared
        store.retry()
        guard store.health == .healthy else { throw ChoreIntentError.homeUnavailable }
        ADHOUSEDPreferences.shared.reloadFromSharedDefaults()
        FocusTimerController.shared.reload()
        return store.container.mainContext
    }

    static func chore(_ idString: String, in context: ModelContext) throws -> ChoreTask {
        guard let id = UUID(uuidString: idString),
              let chore = try context.fetch(FetchDescriptor<ChoreTask>(predicate: #Predicate { $0.id == id })).first,
              !chore.isArchived else {
            throw ChoreIntentError.choreNotFound
        }
        return chore
    }

    /// Waits for reminders, Live Activities, widgets and sync to catch up with the change an intent just made.
    /// The system may suspend the app as soon as the intent returns.
    static func finishFollowUp() async {
        await TaskActionService.followUp?.value
    }
}
