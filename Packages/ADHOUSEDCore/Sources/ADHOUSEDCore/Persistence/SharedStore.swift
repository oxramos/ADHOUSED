import Foundation
import Observation
import SwiftData

/// Locations and identity shared by the app, its widgets and its Live Activities.
public enum SharedAppGroup {
    public static var identifier: String {
        if let configured = Bundle.main.object(forInfoDictionaryKey: "ADHOUSEDAppGroupIdentifier") as? String,
           configured.hasPrefix("group.") {
            return configured
        }
        return "group.com.oxramos.adhoused"
    }

    public static let iCloudContainerID = "iCloud.com.oxramos.adhoused"

    public static var sharedUserDefaults: UserDefaults {
        UserDefaults(suiteName: identifier) ?? .standard
    }

    public static var storeDirectory: URL {
        let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
            ?? URL.applicationSupportDirectory
        let directory = base.appendingPathComponent("ADHOUSEDStore", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    public static var databaseURL: URL {
        storeDirectory.appendingPathComponent("ADHOUSED.store")
    }

    public static var isMainAppProcess: Bool {
        Bundle.main.bundlePath.hasSuffix(".app")
    }

    /// Process-wide container, so the app, Live Activities and App Intents never open competing SQLite coordinators.
    @MainActor
    public static var sharedModelContainer: ModelContainer {
        SharedStore.shared.container
    }

    public static func makeModelContainer(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema([
            Household.self,
            HouseholdMember.self,
            ChoreTask.self,
            CompletionRecord.self,
            DeferralEvent.self
        ])
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        } else {
            configuration = ModelConfiguration(
                schema: schema,
                url: databaseURL,
                allowsSave: true,
                cloudKitDatabase: .none
            )
        }
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}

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

    private init() {
        if SharedAppGroup.isMainAppProcess {
            StoreBackup.backUpBeforeFirstLaunchOfThisBuild()
        }
        (container, health) = Self.open()
    }

    /// Tries the file again, for example after the first unlock following a restart.
    public func retry() {
        guard health != .healthy else { return }
        (container, health) = Self.open()
    }

    /// Moves the unreadable database aside and starts an empty one. The old files stay on the device.
    public func startFresh() throws {
        guard health != .healthy else { return }
        try StoreBackup.moveDamagedStoreAside()
        (container, health) = Self.open()
    }

    private static func open() -> (ModelContainer, StoreHealth) {
        do {
            return (try SharedAppGroup.makeModelContainer(), .healthy)
        } catch {
            do {
                let standIn = try SharedAppGroup.makeModelContainer(inMemory: true)
                return (standIn, .unavailable(reason: error.localizedDescription))
            } catch {
                fatalError("ADHOUSED can't create even an in-memory database: \(error)")
            }
        }
    }
}

/// Keeps copies of the SQLite files so a failed migration never costs the person their chore history.
public enum StoreBackup {
    private static let lastBuildKey = "adhoused.lastBuildThatOpenedStore"
    private static let copiesKept = 2
    private static let fileSuffixes = ["", "-wal", "-shm"]

    static var backupsDirectory: URL {
        SharedAppGroup.storeDirectory.appendingPathComponent("Backups", isDirectory: true)
    }

    static func backUpBeforeFirstLaunchOfThisBuild(
        build: String? = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String,
        defaults: UserDefaults = SharedAppGroup.sharedUserDefaults
    ) {
        guard let build else { return }
        let previousBuild = defaults.string(forKey: lastBuildKey)
        guard previousBuild != build else { return }
        defaults.set(build, forKey: lastBuildKey)
        try? copyStore(
            from: SharedAppGroup.databaseURL,
            to: backupsDirectory.appendingPathComponent("before-build-\(build)", isDirectory: true)
        )
        pruneBackups(in: backupsDirectory, keeping: copiesKept)
    }

    static func moveDamagedStoreAside(now: Date = .now) throws {
        let stamp = Int(now.timeIntervalSince1970)
        let destination = SharedAppGroup.storeDirectory
            .appendingPathComponent("Damaged-\(stamp)", isDirectory: true)
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        for file in storeFiles(at: SharedAppGroup.databaseURL) {
            try FileManager.default.moveItem(at: file, to: destination.appendingPathComponent(file.lastPathComponent))
        }
    }

    static func copyStore(from storeURL: URL, to directory: URL) throws {
        let files = storeFiles(at: storeURL)
        guard !files.isEmpty else { return }
        let manager = FileManager.default
        if manager.fileExists(atPath: directory.path) {
            try manager.removeItem(at: directory)
        }
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        for file in files {
            try manager.copyItem(at: file, to: directory.appendingPathComponent(file.lastPathComponent))
        }
    }

    static func pruneBackups(in directory: URL, keeping count: Int) {
        let manager = FileManager.default
        guard let folders = try? manager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.creationDateKey]
        ) else { return }
        func created(_ url: URL) -> Date {
            (try? url.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
        }
        for folder in folders.sorted(by: { created($0) > created($1) }).dropFirst(count) {
            try? manager.removeItem(at: folder)
        }
    }

    private static func storeFiles(at storeURL: URL) -> [URL] {
        fileSuffixes
            .map { URL(fileURLWithPath: storeURL.path + $0) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }
}
