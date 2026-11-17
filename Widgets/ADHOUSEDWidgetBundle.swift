import WidgetKit
import SwiftUI
import AppIntents
import ADHOUSEDCore
#if canImport(AlarmKit)
import AlarmKit
#endif

struct ADHOUSEDWidgetsIntentsPackage: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] {
        [ADHOUSEDCoreIntentsPackage.self]
    }
}

@main
struct ADHOUSEDWidgetBundle: WidgetBundle {
    var body: some Widget {
        ADHOUSEDFocusWidget()
        ChoreNagLiveActivityWidget()
        SprintTimerLiveActivityWidget()
        if #available(iOS 26.1, *) {
            ChoreCutoffAlarmLiveActivityWidget()
        }
    }
}
