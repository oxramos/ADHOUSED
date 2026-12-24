import ADHOUSEDCore
import CloudKit
import SwiftData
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
        Task { await NagBudgetScheduler.shared.renewAuthorization() }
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

    /// CloudKit announces that someone in the home changed something. The system may suspend the app again as soon as it
    /// hears back, so that waits until reminders and the Lock Screen know about the change.
    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        guard CKNotification(fromRemoteNotificationDictionary: userInfo) != nil else {
            completionHandler(.noData)
            return
        }
        Task { completionHandler(await fetchChanges()) }
    }

    private func fetchChanges() async -> UIBackgroundFetchResult {
        do {
            let context = try IntentHome.open()
            try await HouseholdCloudSyncService.shared.syncWithCloud(in: context)
            FocusTimerController.shared.reconcile(in: context)
            await ReminderCoordinator.shared.reconcileAll(in: context)
            await IntentHome.finishFollowUp()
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

    /// Joins the home that someone was invited to.
    private func accept(_ metadata: CKShare.Metadata) {
        Task {
            // Without a readable database the app is busy explaining that, and the invitation can be opened again
            // later.
            guard let context = try? IntentHome.open() else { return }
            // Setup shows by itself how joining goes.
            let isSetUp = ADHOUSEDPreferences.shared.hasCompletedOnboarding
            do {
                try await HouseholdCloudSyncService.shared.acceptShareInvitation(metadata: metadata, in: context)
                await ReminderCoordinator.shared.reconcileAll(in: context)
            } catch is CancellationError {
                // Something newer took its place, like another invitation.
                return
            } catch {
                // The service keeps what went wrong, and the sharing screen shows it.
            }
            if isSetUp { AppSession.shared.present(.sharing) }
        }
    }
}
