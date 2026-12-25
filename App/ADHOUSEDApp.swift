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
            root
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

    @ViewBuilder
    private var root: some View {
        #if DEBUG
        if let page = DemoLaunch.galleryPage {
            GlanceGallery(page)
        } else {
            AppRoot()
        }
        #else
        AppRoot()
        #endif
    }
}
