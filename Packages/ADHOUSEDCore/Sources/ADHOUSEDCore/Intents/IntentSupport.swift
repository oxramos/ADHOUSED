import AppIntents
import Foundation
import SwiftData
#if os(iOS)
import WidgetKit
#endif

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
    case onBreak(until: Date)
    case notSaved

    public var localizedStringResource: LocalizedStringResource {
        switch self {
        case .homeUnavailable:
            "Your chores can't be read right now. Open ADHOUSED and try again."
        case .choreNotFound:
            "That chore isn't in ADHOUSED anymore."
        case .nothingToDo:
            "Nothing is due right now."
        case .onBreak(let end):
            "You're on a break. Chores are back \(ChorePhrase.moment(end)). You can end the break sooner in ADHOUSED."
        case .notSaved:
            "That couldn't be saved. Open ADHOUSED and try again."
        }
    }
}

/// The household as an intent should see it.
@MainActor
public enum IntentHome {
    /// Opens the shared database after picking up settings and timers changed by other processes.
    /// Throws instead of writing into the empty stand-in used when the database can't be read.
    public static func open() throws -> ModelContext {
        let context = try container().mainContext
        // Siri can be the first to ask after a break, and then chores still have to carry on from where they were. If
        // that can't be saved now, the app does it the next time someone opens it.
        if SharedAppGroup.isMainAppProcess { try? TaskActionService.reconcileElapsedVacationBreaks(in: context) }
        return context
    }

    /// The same database for reading only. A new context always sees what other processes saved last, while the shared
    /// one can hold on to older values.
    static func reader() throws -> ModelContext {
        let context = ModelContext(try container())
        context.autosaveEnabled = false
        return context
    }

    private static func container() throws -> ModelContainer {
        let store = SharedStore.shared
        store.retry()
        guard store.health == .healthy else { throw ChoreIntentError.homeUnavailable }
        ADHOUSEDPreferences.shared.reloadFromSharedDefaults()
        FocusTimerController.shared.reload()
        return store.container
    }

    static func chore(_ idString: String, in context: ModelContext) throws -> ChoreTask {
        guard let id = UUID(uuidString: idString),
              let chore = try context.fetch(FetchDescriptor<ChoreTask>(predicate: #Predicate { $0.id == id })).first,
              !chore.isArchived else {
            throw ChoreIntentError.choreNotFound
        }
        return chore
    }

    /// What to do next, picked the way the Today screen does it. Throws when there is nothing, and says why.
    static func upNext(in context: ModelContext, now: Date = .now) throws -> ChoreTask {
        if let window = ADHOUSEDPreferences.shared.activeVacationBreak(at: now) {
            throw ChoreIntentError.onBreak(until: window.endDate)
        }
        guard let chore = ChoresForToday(in: try HomeRecords(in: context), now: now).upNext else {
            throw ChoreIntentError.nothingToDo
        }
        return chore
    }

    /// Makes a change for someone who is waiting for an answer. What goes wrong while saving means nothing to them, so
    /// they hear what they can do instead.
    public static func change<Result>(_ change: () throws -> Result) throws -> Result {
        do {
            return try change()
        } catch let error as ChoreIntentError {
            throw error
        } catch {
            throw ChoreIntentError.notSaved
        }
    }

    /// Waits for reminders, Live Activities, widgets and sync to catch up with the change an intent just made.
    /// The system may suspend the app as soon as the intent returns.
    public static func finishFollowUp() async {
        await TaskActionService.followUp?.value
        reloadControls()
    }

    /// Controls show the next chore, the running timer and whether reminders are on.
    static func reloadControls() {
        #if os(iOS)
        ControlCenter.shared.reloadAllControls()
        #endif
    }
}
