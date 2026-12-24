import ADHOUSEDCore
import CloudKit
import UIKit
import UserNotifications

final class AppDelegate: NSObject, UIApplicationDelegate {
    private let notificationHandler = NotificationHandler()

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // Set before launch finishes, so the tap that opened the app is delivered too.
        UNUserNotificationCenter.current().delegate = notificationHandler
        NagBudgetScheduler.shared.registerInteractiveCategories()
        application.registerForRemoteNotifications()
        return true
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }

    /// CloudKit announces that someone in the household changed something.
    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any]
    ) async -> UIBackgroundFetchResult {
        guard CKNotification(fromRemoteNotificationDictionary: userInfo) != nil else { return .noData }
        let context = SharedAppGroup.sharedModelContainer.mainContext
        do {
            try await HouseholdCloudSyncService.shared.syncWithCloud(in: context)
            await ReminderCoordinator.shared.reconcileAll(in: context)
            return .newData
        } catch {
            return .failed
        }
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        if let metadata = connectionOptions.cloudKitShareMetadata {
            accept(metadata)
        }
    }

    func windowScene(
        _ windowScene: UIWindowScene,
        userDidAcceptCloudKitShareWith cloudKitShareMetadata: CKShare.Metadata
    ) {
        accept(cloudKitShareMetadata)
    }

    private func accept(_ metadata: CKShare.Metadata) {
        Task { @MainActor in
            let context = SharedAppGroup.sharedModelContainer.mainContext
            try? await HouseholdCloudSyncService.shared.acceptShareInvitation(metadata: metadata, in: context)
            await ReminderCoordinator.shared.reconcileAll(in: context)
        }
    }
}
