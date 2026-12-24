import Foundation
import UserNotifications
#if os(iOS)
import ActivityKit
import os
#endif

/// Mirrors the running timer outside the app: its Live Activity and the alert when time is up.
@MainActor
enum FocusTimerPresenter {
    static let alertIdentifier = "adhoused.timer.end"

    static func show(_ session: FocusTimerSession?, ending: FocusTimerController.Ending?) async {
        await LockScreenQueue.run {
            #if os(iOS)
            // First, because it answers the button someone just pressed.
            await updateLiveActivity(for: session, ending: ending)
            await TodayActivityController.timerChanged(choreID: session?.taskID)
            #endif
            await updateEndAlert(for: session)
            if let work = session?.work(at: .now) { await NagBudgetScheduler.shared.holdBack(about: work) }
        }
    }

    // MARK: Alert

    private static func updateEndAlert(for session: FocusTimerSession?) async {
        guard NagBudgetScheduler.canAccessNotificationCenter else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [alertIdentifier])
        center.removeDeliveredNotifications(withIdentifiers: [alertIdentifier])

        guard let session, !session.isPaused else { return }
        let seconds = session.remaining()
        guard seconds >= 1 else { return }
        let request = UNNotificationRequest(
            identifier: alertIdentifier,
            content: ReminderContent.timeIsUp(choreID: session.taskID, choreTitle: session.taskTitle),
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        )
        try? await center.add(request)
    }

    // MARK: Live Activity

    #if os(iOS)
    private typealias TimerActivity = Activity<FocusTimerActivityAttributes>

    /// As long as the finished chore can be taken back with one tap.
    private static let doneStays = TaskActionService.widgetUndoGraceSeconds
    /// A running timer matters more than the day's list.
    private static let relevance = 100.0
    private static let log = Logger(subsystem: "ADHOUSED", category: "Live Activity")

    /// Activities that show their last words already. It can take the system a moment to report them as ended.
    private static var ended: Set<String> = []

    private static func isRunning(_ activity: TimerActivity) -> Bool {
        !ended.contains(activity.id) && (activity.activityState == .active || activity.activityState == .stale)
    }

    /// Takes down what isn't true anymore: a timer that was forgotten, one that ended while the app couldn't say so,
    /// and a finished chore that was taken back.
    static func endLeftovers(doneToday: Set<UUID>, now: Date) async {
        await LockScreenQueue.run {
            // Read when it's this change's turn, because a new timer may have started by then.
            let session = FocusTimerController.shared.session
            let current = session.flatMap { $0.isForgotten(at: now) ? nil : $0.taskID }
            for activity in TimerActivity.activities {
                let choreID = activity.attributes.choreID
                guard choreID != current, isRunning(activity) || !doneToday.contains(choreID) else { continue }
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    private static func updateLiveActivity(
        for session: FocusTimerSession?,
        ending: FocusTimerController.Ending?
    ) async {
        let activities = TimerActivity.activities
        let running = activities.filter(isRunning)
        guard let session else {
            for activity in running { await end(activity, ending: ending) }
            return
        }

        let content = content(for: session)
        let current = running.first { $0.attributes.choreID == session.taskID }
        if let current {
            await current.update(content)
        } else {
            start(content, choreID: session.taskID)
        }
        // There is one timer, so whatever an earlier one left behind makes room for it.
        for activity in activities where activity.id != current?.id {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    private static func start(_ content: ActivityContent<FocusTimerActivityState>, choreID: UUID) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let attributes = FocusTimerActivityAttributes(choreID: choreID)
        do {
            _ = try TimerActivity.request(attributes: attributes, content: content, pushType: nil)
        } catch {
            // The timer itself runs on, and its alert still comes.
            log.error("The timer's activity didn't start: \(error)")
        }
    }

    private static func content(for session: FocusTimerSession) -> ActivityContent<FocusTimerActivityState> {
        let span = session.countdownInterval
        let phase: FocusTimerActivityState.Phase = session.isPaused
            ? .paused(secondsLeft: Int(session.remaining().rounded(.up)), fractionLeft: session.fractionRemaining())
            : .running(start: span.lowerBound, end: span.upperBound)
        return ActivityContent(
            state: FocusTimerActivityState(
                choreTitle: String(session.taskTitle.prefix(120)),
                iconSymbol: session.iconSymbol,
                phase: phase,
                nextStep: session.nextStep.map { String($0.prefix(120)) },
                look: .current
            ),
            staleDate: session.isPaused ? nil : session.endsAt,
            relevanceScore: relevance
        )
    }

    private static func end(_ activity: TimerActivity, ending: FocusTimerController.Ending?) async {
        ended.insert(activity.id)
        guard case .choreDone(let minutes) = ending else {
            await activity.end(nil, dismissalPolicy: .immediate)
            return
        }
        var state = activity.content.state
        state.phase = .done(minutesSpent: minutes)
        await activity.end(
            ActivityContent(state: state, staleDate: nil, relevanceScore: relevance),
            dismissalPolicy: .after(.now.addingTimeInterval(doneStays))
        )
    }
    #endif
}

extension FocusTimerSession {
    /// What someone is working on right now, or `nil` when the timer is paused or time is up.
    func work(at now: Date) -> ChoreOnTimer? {
        !isPaused && endsAt > now ? ChoreOnTimer(choreID: taskID, end: endsAt) : nil
    }

    /// The time ran out a good while ago and nobody came back to say how it went.
    func isForgotten(at now: Date) -> Bool {
        !isPaused && now.timeIntervalSince(endsAt) > 3600
    }
}
