import Foundation
import Observation
import SwiftData

public enum StoreHealth: Equatable, Sendable {
    case healthy
    /// The database file could not be opened. `SharedStore.container` is an empty in-memory stand-in,
    /// so the app must not present it as the person's household.
    case unavailable(reason: String)
}

/// Opens the household database once per process and says so when it can't, instead of quietly showing an empty home.
@MainActor
@Observable
public final class SharedStore {
    public static let shared = SharedStore()

    public private(set) var container: ModelContainer
    public private(set) var health: StoreHealth
    /// Kept after the file could be opened after all, because screens may use it for a moment longer.
    @ObservationIgnored private var standIn: ModelContainer?
    private let open: @MainActor () throws -> ModelContainer

    init(open: @escaping @MainActor () throws -> ModelContainer = SharedStore.openFile) {
        self.open = open
        do {
            container = try open()
            health = .healthy
        } catch {
            container = Self.makeStandIn()
            health = .unavailable(reason: error.localizedDescription)
            standIn = container
        }
    }

    /// Tries the file again, for example after the first unlock following a restart.
    public func retry() {
        guard health != .healthy else { return }
        do {
            container = try open()
            health = .healthy
        } catch {
            health = .unavailable(reason: error.localizedDescription)
        }
    }

    /// The context to use for comparing the home with another copy of it. Throws while the database can't be opened,
    /// because the empty stand-in would look like a home where everything was deleted.
    func verified(_ context: ModelContext) throws -> ModelContext {
        retry()
        guard health == .healthy else { throw CloudSyncError.databaseUnavailable }
        return context.container === container ? context : container.mainContext
    }

    /// Throws for the empty stand-in. What it doesn't have isn't deleted, and what's saved there is gone when the app
    /// closes.
    func refuseStandIn(_ context: ModelContext) throws {
        if context.container === standIn { throw CloudSyncError.databaseUnavailable }
    }

    /// Moves the unreadable database aside and starts an empty one. The old files stay on the device.
    public func startFresh() throws {
        guard health != .healthy else { return }
        try StoreBackup.moveDamagedStoreAside()
        retry()
        guard health == .healthy else { return }
        // Reminders for chores that are gone have to stop, and a shared home comes back from iCloud.
        FollowUp.start(in: container.mainContext, now: .now, sharesChange: true)
    }

    private static func openFile() throws -> ModelContainer {
        // Opening it may change it for this version of the app, and a widget is often the first to do that.
        if SharedAppGroup.isAppOrExtension { StoreBackup.backUpBeforeThisBuildOpensStore() }
        return try SharedAppGroup.makeModelContainer()
    }

    private static func makeStandIn() -> ModelContainer {
        do {
            return try SharedAppGroup.makeModelContainer(inMemory: true)
        } catch {
            fatalError("ADHOUSED can't create even an in-memory database: \(error)")
        }
    }
}
