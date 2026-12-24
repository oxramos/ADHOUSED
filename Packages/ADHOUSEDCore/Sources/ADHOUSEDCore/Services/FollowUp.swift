import Foundation
import SwiftData
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Lets everything outside the app's own screens catch up with a change: widgets, reminders, Live Activities and the
/// other iPhones in a shared home.
@MainActor
enum FollowUp {
    /// Finishes when reminders and Live Activities show the latest change, or after a few seconds if the system never
    /// answers. An App Intent that waits for it can't get stuck.
    private(set) static var latest: Task<Void, Never>?
    private static let longestWait: Duration = .seconds(10)

    /// - Parameter sharesChange: False for changes that came from another iPhone, which would otherwise go back and
    ///   forth forever.
    static func start(in context: ModelContext, now: Date, sharesChange: Bool) {
        reloadWidgets()
        reloadControls()
        guard SharedAppGroup.isMainAppProcess else { return }
        // Several changes in a row share a pass. Each of them waits for one that began after it was made.
        let reminders = Task { await ReminderCoordinator.shared.reconcileAll(in: context, now: now) }
        latest = Task { await reminders.wait(atMost: longestWait) }
        if sharesChange { HouseholdCloudSyncService.shared.pushChangesIfConnected(in: context) }
    }

    private static func reloadWidgets() {
        #if canImport(WidgetKit)
        // Without an app around it, WidgetKit refuses to work.
        if SharedAppGroup.isAppOrExtension { WidgetCenter.shared.reloadAllTimelines() }
        #endif
    }

    /// Controls show the next chore, the running timer and whether reminders are on.
    static func reloadControls() {
        #if os(iOS)
        ControlCenter.shared.reloadAllControls()
        #endif
    }
}
