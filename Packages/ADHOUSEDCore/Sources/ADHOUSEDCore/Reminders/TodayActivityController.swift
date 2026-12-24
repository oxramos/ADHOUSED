#if os(iOS)
import ActivityKit
import Foundation
import os

/// Puts the day's plan on the Lock Screen: one activity a day, replaced before the system's time limit ends it.
@MainActor
enum TodayActivityController {
    private typealias TodayActivity = Activity<TodayActivityAttributes>

    /// The system ends activities after eight hours.
    private static let longestLife: TimeInterval = 7.5 * 3600
    private static let finishedStays: TimeInterval = 10 * 60
    private static let relevance = 50.0
    private static let log = Logger(subsystem: "ADHOUSED", category: "Live Activity")

    /// What was decided before the first wait, to be carried out by `finish(_:)`.
    struct Update {
        fileprivate let now: Date
        fileprivate let today: TodayActivityPlan?
        fileprivate let morning: MorningActivityPlan?
        /// The start that is scheduled with the system, if there is one.
        let announcement: MorningAnnouncement?

        /// When the activity needs another look. It has a single stale date, and while that one takes back the offer to
        /// undo, nothing would end the day.
        var undoEnd: Date? {
            guard let today, !today.isFinished, let undoEnd = today.state.justFinished?.undoUntil else { return nil }
            return today.staleDate == undoEnd ? undoEnd : nil
        }
    }

    /// Starts today's activity and schedules the next morning's where that is needed and possible. Both happen right
    /// away, so reminders can be planned around them.
    static func begin(with planner: TodayActivityPlanner, startsEachMorning: Bool) -> Update {
        let now = planner.due.now
        let isAllowed = ActivityAuthorizationInfo().areActivitiesEnabled
        if !isAllowed { StartedActivities.forgetAll() }

        let current = running(on: now, calendar: planner.due.calendar)
        let today = planner.plan(following: current?.content.state)
        if isAllowed, let today, today.canStart { startIfNeeded(today, replacing: current, with: planner) }

        let hasActivityToday = running(on: now, calendar: planner.due.calendar) != nil
            || StartedActivities.contains(startedOn: now, calendar: planner.due.calendar)
        let morning = startsEachMorning ? planner.morningPlan(hasActivityToday: hasActivityToday) : nil
        let isScheduled = isAllowed && morning.map { schedule($0, mode: planner.mode) } == true
        return Update(
            now: now,
            today: today,
            morning: morning,
            announcement: isScheduled ? morning.map { .init(date: $0.start, choreIDs: $0.choreIDs) } : nil
        )
    }

    /// Brings every activity in line with the plan and removes those that aren't part of it.
    static func finish(_ update: Update, calendar: Calendar) async {
        await LockScreenQueue.run { await apply(update, calendar: calendar) }
    }

    /// Steps back while the current chore's timer has the Lock Screen, and returns afterwards. For use inside a change
    /// in the `LockScreenQueue`.
    static func timerChanged(choreID: UUID?) async {
        for activity in TodayActivity.activities where activity.isRunning {
            let content = activity.content
            var state = content.state
            state.isOnTimer = choreID != nil && state.chore?.id == choreID
            guard state != content.state else { continue }
            await activity.update(Self.content(state, staleDate: content.staleDate))
        }
    }

    private static func apply(_ update: Update, calendar: Calendar) async {
        let current = running(on: update.now, calendar: calendar)
        if let current { await show(update.today, on: current, now: update.now) }

        for activity in TodayActivity.activities where activity.id != current?.id {
            switch activity.activityState {
            case .pending:
                await reschedule(activity, for: update.morning)
            case .ended where current == nil && isStillTrue(activity, in: update.today):
                break
            case .dismissed:
                break
            default:
                await remove(activity)
            }
        }
    }

    // MARK: Today

    private static func running(on day: Date, calendar: Calendar) -> TodayActivity? {
        TodayActivity.activities
            .filter { $0.isRunning && calendar.isDate($0.attributes.start, inSameDayAs: day) }
            .max { $0.attributes.start < $1.attributes.start }
    }

    private static func startIfNeeded(
        _ plan: TodayActivityPlan,
        replacing current: TodayActivity?,
        with planner: TodayActivityPlanner
    ) {
        let now = planner.due.now
        if let current {
            guard now.timeIntervalSince(current.attributes.start) >= longestLife else { return }
        } else if StartedActivities.wereRemoved(
            on: now, mode: planner.mode, existing: TodayActivity.activities.map(\.id), calendar: planner.due.calendar
        ) {
            return
        }
        do {
            let activity = try TodayActivity.request(
                attributes: TodayActivityAttributes(start: now),
                content: content(plan.state, staleDate: plan.staleDate),
                pushType: nil
            )
            StartedActivities.add(id: activity.id, start: now, mode: planner.mode)
        } catch ActivityAuthorizationError.visibility {
            // Only the app on screen may start one. The next time it opens is early enough.
        } catch {
            log.error("Today's activity didn't start: \(error)")
        }
    }

    private static func show(_ plan: TodayActivityPlan?, on activity: TodayActivity, now: Date) async {
        guard let plan else {
            await remove(activity)
            return
        }
        let content = content(plan.state, staleDate: plan.staleDate)
        if plan.isFinished {
            StartedActivities.remove(id: activity.id)
            await activity.end(content, dismissalPolicy: .after(now.addingTimeInterval(finishedStays)))
        } else if activity.content.state != plan.state || activity.content.staleDate != plan.staleDate {
            await activity.update(content)
        }
    }

    /// An activity that has ended stays on the Lock Screen for a while, but nothing can change it anymore.
    private static func isStillTrue(_ activity: TodayActivity, in plan: TodayActivityPlan?) -> Bool {
        guard let plan else { return false }
        return activity.content.state.chore?.id == plan.state.chore?.id
    }

    private static func remove(_ activity: TodayActivity) async {
        StartedActivities.remove(id: activity.id)
        await activity.end(nil, dismissalPolicy: .immediate)
    }

    // MARK: Next morning

    /// Returns whether an activity is going to start by itself then.
    private static func schedule(_ plan: MorningActivityPlan, mode: LiveActivityMode) -> Bool {
        if TodayActivity.activities.contains(where: { $0.isPending(at: plan.start) }) { return true }
        do {
            let activity = try TodayActivity.request(
                attributes: TodayActivityAttributes(start: plan.start),
                content: content(plan.state, staleDate: plan.staleDate),
                pushType: nil,
                style: .standard,
                alertConfiguration: AlertConfiguration(
                    title: "\(NotificationCopy.morning.title)",
                    body: "\(NotificationCopy.morning.body)",
                    sound: .default
                ),
                start: plan.start
            )
            StartedActivities.add(id: activity.id, start: plan.start, mode: mode)
            return true
        } catch ActivityAuthorizationError.visibility {
            return false
        } catch {
            log.error("The next morning's activity wasn't scheduled: \(error)")
            return false
        }
    }

    private static func reschedule(_ activity: TodayActivity, for plan: MorningActivityPlan?) async {
        guard let plan, activity.isPending(at: plan.start) else {
            await remove(activity)
            return
        }
        if activity.content.state != plan.state {
            await activity.update(content(plan.state, staleDate: plan.staleDate))
        }
    }

    private static func content(_ state: TodayActivityState, staleDate: Date?) -> ActivityContent<TodayActivityState> {
        ActivityContent(state: state, staleDate: staleDate, relevanceScore: relevance)
    }
}

private extension Activity<TodayActivityAttributes> {
    var isRunning: Bool { activityState == .active || activityState == .stale }

    func isPending(at start: Date) -> Bool {
        activityState == .pending && attributes.start == start
    }
}
#endif
