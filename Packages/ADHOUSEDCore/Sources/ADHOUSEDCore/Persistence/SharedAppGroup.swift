import Foundation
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
    static let databaseName = "ADHOUSED.store"

    public static var sharedUserDefaults: UserDefaults {
        UserDefaults(suiteName: identifier) ?? .standard
    }

    public static var storeDirectory: URL {
        // macOS doesn't let unit tests, which run without an app, into the shared folder.
        let base = isAppOrExtension
            ? FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
                ?? URL.applicationSupportDirectory
            : URL.temporaryDirectory
        let directory = base.appendingPathComponent("ADHOUSEDStore", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    public static var databaseURL: URL {
        storeDirectory.appendingPathComponent(databaseName)
    }

    public static var isMainAppProcess: Bool {
        Bundle.main.bundlePath.hasSuffix(".app")
    }

    /// False in unit tests, which run without an app.
    static var isAppOrExtension: Bool {
        ["app", "appex"].contains(Bundle.main.bundleURL.pathExtension)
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
