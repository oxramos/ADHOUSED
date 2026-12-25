import Foundation
import SwiftData
import Testing
@testable import ADHOUSEDCore

@Suite("When the database can't be opened")
@MainActor
struct SharedStoreTests {
    /// A database file that can't be read until someone unlocks the iPhone.
    private final class LockedFile {
        var isLocked = true
        private let container: ModelContainer

        @MainActor
        init() throws {
            container = try SharedAppGroup.makeModelContainer(inMemory: true)
            container.mainContext.insert(Household(name: "Home"))
            try container.mainContext.save()
        }

        func open() throws -> ModelContainer {
            if isLocked { throw CocoaError(.fileReadNoPermission) }
            return container
        }
    }

    private func homes(in context: ModelContext) throws -> Int {
        try context.fetch(FetchDescriptor<Household>()).count
    }

    @Test("It says so, and nothing is compared with or saved in the empty stand-in")
    func unavailable() throws {
        let file = try LockedFile()
        let store = SharedStore { try file.open() }
        guard case .unavailable = store.health else {
            Issue.record("A locked file can't be healthy")
            return
        }
        let standIn = store.container.mainContext
        #expect(try homes(in: standIn) == 0)
        #expect(throws: CloudSyncError.databaseUnavailable) { try store.verified(standIn) }
        #expect(throws: CloudSyncError.databaseUnavailable) { try store.refuseStandIn(standIn) }
    }

    @Test("Trying again finds the home, and the stand-in stays refused")
    func retry() throws {
        let file = try LockedFile()
        let store = SharedStore { try file.open() }
        let standIn = store.container.mainContext

        store.retry()
        #expect(store.container === standIn.container)
        #expect(store.health != .healthy)

        file.isLocked = false
        store.retry()
        #expect(store.health == .healthy)
        #expect(try homes(in: store.container.mainContext) == 1)
        // A screen may still hold on to the stand-in for a moment.
        #expect(throws: CloudSyncError.databaseUnavailable) { try store.refuseStandIn(standIn) }
        #expect(try homes(in: store.verified(standIn)) == 1)
    }

    @Test("Everything that needs the home tries again by itself")
    func verifiedTriesAgain() throws {
        let file = try LockedFile()
        let store = SharedStore { try file.open() }
        file.isLocked = false
        #expect(try homes(in: store.verified(store.container.mainContext)) == 1)
        #expect(store.health == .healthy)
    }

    @Test("A database that works is used as it is")
    func healthy() throws {
        let file = try LockedFile()
        file.isLocked = false
        let store = SharedStore { try file.open() }
        let context = store.container.mainContext
        #expect(store.health == .healthy)
        #expect(try store.verified(context) === context)
        #expect(throws: Never.self) { try store.refuseStandIn(context) }
    }
}
