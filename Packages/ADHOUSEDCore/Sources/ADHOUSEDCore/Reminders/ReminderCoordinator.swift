import Foundation
import Observation
import SwiftData
import os
#if os(iOS)
import ActivityKit
#endif
#if canImport(AlarmKit) && os(iOS)
import AlarmKit
#endif

/// Keeps everything outside the app in step with the stored home: the Live Activity, reminders, the badge and alarms.
@MainActor
@Observable
public final class ReminderCoordinator {
    public static let shared = ReminderCoordinator()

    /// Whether iOS lets the app show Live Activities.
    public private(set) var areLiveActivitiesAllowed = false
    /// Whether iOS lets the app ring alarms.
    public private(set) var areAlarmsAllowed = false
    /// Reminders the system is going to deliver by itself.
    public private(set) var scheduledReminderCount = 0
    public private(set) var nextReminderDate: Date?

    private let passes = LatestRequestRunner<(context: ModelContext, now: Date)> { request in
        await ReminderCoordinator.shared.catchUp(in: request.context, now: request.now)
    }
    @ObservationIgnored private var secondLook: Task<Void, Never>?
    @ObservationIgnored private var hasEndedRetiredActivities = false
    private let log = Logger(subsystem: "ADHOUSED", category: "Reminders")

    private init() {}

    /// Returns once everything reflects the home as it was at this call or later, even when another pass is running
    /// already. App Intents depend on that, because the system may suspend the app as soon as they return.
    public func reconcileAll(in context: ModelContext, now: Date = .now) async {
        await passes.run((context, now))
    }

    /// When the Lock Screen or the reminders are out of date again without anyone touching the app. `nil` when the home
    /// can't be read.
    public func nextChange(in context: ModelContext, now: Date = .now) -> Date? {
        try? HomeForReminders(in: context, now: now, calendar: .current).nextChange
    }

    private func catchUp(in context: ModelContext, now: Date) async {
        do {
            // Breaks that are over and promises that have expired decide what is due, so they come first.
            try TaskActionService.reconcileElapsedVacationBreaks(in: context, now: now)
            try TaskActionService.reconcileExpiredClaims(in: context, now: now)
        } catch {
            log.error("Couldn't tidy up before planning: \(error)")
        }
        #if os(iOS)
        guard SharedAppGroup.isMainAppProcess, SharedStore.shared.health == .healthy else { return }
        do {
            await apply(try HomeForReminders(in: context, now: now, calendar: .current), in: context)
        } catch {
            // What is on the Lock Screen now is still the best answer.
            log.error("Couldn't read the home: \(error)")
        }
        #endif
    }

    #if os(iOS)
    private func apply(_ home: HomeForReminders, in context: ModelContext) async {
        let preferences = ADHOUSEDPreferences.shared
        let (now, calendar) = (home.due.now, home.due.calendar)
        refreshPermissions()

        // Everything that reads chores happens before the first wait. After that they may have changed or be gone.
        let look = LiveActivityLook.current
        let alarms = home.alarms
        let (remindedChoreIDs, doneToday) = (home.remindedChoreIDs, home.doneToday)
        let badge = preferences.showsBadge ? home.badgeCount : nil
        if #available(iOS 26.1, *) { ChoreAlarmScheduler.silence(exceptFor: home.dueChoreIDs) }
        let activity = TodayActivityController.begin(
            with: home.todayActivity,
            startsEachMorning: preferences.startsLiveActivityEachMorning
        )
        let reminders = home.reminders(alarmsCanRing: areAlarmsAllowed, announcement: activity.announcement)

        await TodayActivityController.finish(activity, calendar: calendar)
        lookAgain(after: activity.undoEnd?.timeIntervalSince(now), in: context)
        await FocusTimerPresenter.endLeftovers(doneToday: doneToday, now: now)
        if #available(iOS 26.1, *) { await ChoreAlarmScheduler.schedule(alarms, look: look) }

        let scheduler = NagBudgetScheduler.shared
        await scheduler.clearDelivered(exceptAbout: remindedChoreIDs)
        await scheduler.showBadge(badge)
        let scheduled = await scheduler.schedule(
            reminders,
            showsBadge: preferences.showsBadge,
            now: now,
            calendar: calendar
        )
        scheduledReminderCount = scheduled.count
        nextReminderDate = scheduled.first?.fireDate

        if !hasEndedRetiredActivities {
            hasEndedRetiredActivities = true
            await RetiredActivities.end()
        }
    }

    /// Plans one more pass for the moment the Lock Screen stops offering to undo. After a tap there the app is about to
    /// be suspended, but iOS gives it the few seconds this takes.
    private func lookAgain(after seconds: TimeInterval?, in context: ModelContext) {
        secondLook?.cancel()
        guard let seconds else { return }
        let time = BackgroundTime(for: "Updating the Live Activity after an offer to undo")
        secondLook = Task {
            defer { time.end() }
            try? await Task.sleep(for: .seconds(seconds + 1))
            if !Task.isCancelled { await reconcileAll(in: context) }
        }
    }

    private func refreshPermissions() {
        areLiveActivitiesAllowed = ActivityAuthorizationInfo().areActivitiesEnabled
        if #available(iOS 26.1, *) { areAlarmsAllowed = ChoreAlarmScheduler.isAllowed }
    }
    #endif

    // MARK: Permission

    #if canImport(AlarmKit) && os(iOS)
    /// Asks for permission to ring alarms and returns whether there is one now.
    @available(iOS 26.1, *)
    public func requestAlarmKitPermission() async -> Bool {
        let state = try? await AlarmManager.shared.requestAuthorization()
        areAlarmsAllowed = state == .authorized
        return areAlarmsAllowed
    }
    #endif
}
