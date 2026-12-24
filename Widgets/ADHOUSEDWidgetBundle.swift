import WidgetKit
import SwiftUI
import AppIntents
import ADHOUSEDCore

struct ADHOUSEDWidgetsIntentsPackage: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] {
        [ADHOUSEDCoreIntentsPackage.self]
    }
}

@main
struct ADHOUSEDWidgetBundle: WidgetBundle {
    var body: some Widget {
        ChoresWidget()
        HomeWidget()
        TimerControl()
        WhatsNextControl()
        AddChoreControl()
        PauseRemindersControl()
        TodayLiveActivity()
        TimerLiveActivity()
        ChoreAlarmLiveActivity()
    }
}
