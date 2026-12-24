import ADHOUSEDCore
import AppIntents
import SwiftData
import SwiftUI

struct ADHOUSEDAppIntentsPackage: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] {
        [ADHOUSEDCoreIntentsPackage.self]
    }
}

@main
struct ADHOUSEDApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var session = AppSession.shared
    @State private var preferences = ADHOUSEDPreferences.shared
    @State private var timer = FocusTimerController.shared
    @State private var store = SharedStore.shared

    init() {
        ADHOUSEDFontRegistry.registerFontsIfNeeded()
        #if DEBUG
        DemoLaunch.apply(ProcessInfo.processInfo.arguments)
        #endif
    }

    var body: some Scene {
        WindowGroup {
            AppRoot()
                .environment(session)
                .environment(preferences)
                .environment(timer)
                .environment(store)
                .modelContainer(store.container)
        }
        .backgroundTask(.appRefresh(BackgroundRefresh.identifier)) {
            await BackgroundRefresh.run()
        }
    }
}
