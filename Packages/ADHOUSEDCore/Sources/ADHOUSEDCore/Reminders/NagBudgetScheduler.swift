import Foundation
import UserNotifications

public struct PlannedNagSlot: Sendable, Equatable, Identifiable {
    public var id: String {
        if isWeeklyDigestSummary {
            return "digest-\(Int(fireDate.timeIntervalSince1970))"
        }
        return "\(taskID.uuidString)-\(Int(fireDate.timeIntervalSince1970))"
    }
    public let taskID: UUID
    public let taskTitle: String
    public let roomTitle: String
    public let fireDate: Date
    public let sequenceIndex: Int
    public let nagIntervalMinutes: Int
    public let estimatedMinutes: Int
    public let intensityTier: ReminderIntensityTier
    public let isWeeklyDigestSummary: Bool
    public let bundledTaskTitles: [String]
    public let firstStep: String

    public init(
        taskID: UUID,
        taskTitle: String,
        roomTitle: String,
        fireDate: Date,
        sequenceIndex: Int,
        nagIntervalMinutes: Int,
        estimatedMinutes: Int,
        intensityTier: ReminderIntensityTier,
        isWeeklyDigestSummary: Bool = false,
        bundledTaskTitles: [String] = [],
        firstStep: String = ""
    ) {
        self.taskID = taskID
        self.taskTitle = taskTitle
        self.roomTitle = roomTitle
        self.fireDate = fireDate
        self.sequenceIndex = sequenceIndex
        self.nagIntervalMinutes = nagIntervalMinutes
        self.estimatedMinutes = estimatedMinutes
        self.intensityTier = intensityTier
        self.isWeeklyDigestSummary = isWeeklyDigestSummary
        self.bundledTaskTitles = bundledTaskTitles
        self.firstStep = firstStep
    }
}

public enum NagNotificationConstants {
    public static let categoryIdentifier = "ADHOUSED_CHORE_NAG"
    public static let timerCategoryIdentifier = "ADHOUSED_TIMER"
    public static let actionExtendTimer = "ADHOUSED_ACTION_EXTEND_TIMER"
    public static let actionComplete = "ADHOUSED_ACTION_COMPLETE"
    public static let actionStart2MinTimer = "ADHOUSED_ACTION_START_2M"
    public static let actionSnooze2Hours = "ADHOUSED_ACTION_SNOOZE_2H"
    public static let actionPause1Hour = "ADHOUSED_ACTION_PAUSE_1H"
    public static let actionAway3Hours = "ADHOUSED_ACTION_AWAY_3H"
    public static let requestPrefix = "adhoused.nag."
    /// Keep safely below iOS's 64 pending local notification limit per app.
    public static let maxBudgetSlots = 56
}

public enum NagSlotPlanner {
    /// Deterministically computes the rolling notification cascade across all actionable tasks
    /// for the active household member, respecting Awake Hours, Timed "Away / Busy" pauses,
    /// and scheduled or active Vacation / Break Date & Time windows.
    public static func computeSlots(
        tasks: [ChoreTask],
        household: Household?,
        activeMemberID: UUID?,
        vacationBreaks: [VacationBreakWindow]? = nil,
        openChoresDigestConfig: OpenChoresDigestConfig? = nil,
        quietTodayTaskIDs: Set<UUID>? = nil,
        maxSlots: Int = NagNotificationConstants.maxBudgetSlots,
        horizonHours: Int = 36,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [PlannedNagSlot] {
        let awakeStart = household?.awakeStartMinutes ?? (8 * 60 + 30)
        let awakeEnd = max(awakeStart + 60, household?.awakeEndMinutes ?? (21 * 60 + 30))
        let globalPauseUntil = household?.awayPauseUntil
        let resolvedBreaks = (vacationBreaks ?? ADHOUSEDPreferences.shared.activeOrUpcomingVacationBreaks(at: now))
            .filter { $0.endDate > now }
            .sorted { $0.startDate < $1.startDate }
        let resolvedDigestConfig = openChoresDigestConfig ?? ADHOUSEDPreferences.shared.openChoresDigestConfig

        let resolvedQuietTodayIDs: Set<UUID> = {
            if let quietTodayTaskIDs { return quietTodayTaskIDs }
            guard let cap = ADHOUSEDPreferences.shared.activeDailyCapacity(at: now, calendar: calendar) else {
                return []
            }
            let pairs = tasks
                .filter { !$0.isArchived && $0.isActionable(forMemberID: activeMemberID, at: now) }
                .map { ($0, FreshnessCalculator.snapshot(for: $0, now: now, activeVacationBreak: nil, calendar: calendar)) }
            return DayPlanner.buildTodayPlan(from: pairs, capacity: cap, memberID: activeMemberID, now: now).quietDeferredIDSet
        }()

        let horizonEnd = now.addingTimeInterval(Double(horizonHours) * 3600.0)
        var candidates: [PlannedNagSlot] = []

        for task in tasks where !task.isArchived && task.remindersEnabled {
            // Flexible "When Able" chores never use repeating per-chore nag cascades!
            guard task.scheduleMode != .flexibleWhenAble else { continue }
            guard task.isActionable(forMemberID: activeMemberID, at: now) else { continue }
            // Evaluate raw snapshot without active break override so slots immediately after a break ends are still planned if within horizon
            let rawSnap = FreshnessCalculator.snapshot(for: task, now: now, activeVacationBreak: nil, calendar: calendar)

            // Only schedule nag cascades for tasks actionable today (or whose due date falls inside horizon)
            guard rawSnap.isActionableToday || rawSnap.dueDate <= horizonEnd else { continue }

            let intervalSec = Double(max(15, task.nagIntervalMinutes)) * 60.0
            var earliestStart = max(now.addingTimeInterval(60), rawSnap.isActionableToday ? now.addingTimeInterval(intervalSec) : rawSnap.dueDate)

            if resolvedQuietTodayIDs.contains(task.id) {
                let startOfToday = calendar.startOfDay(for: now)
                let tomorrowStart = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? now.addingTimeInterval(86_400)
                let tomorrowAwake = tomorrowStart.addingTimeInterval(Double(awakeStart * 60))
                if tomorrowAwake > earliestStart {
                    earliestStart = tomorrowAwake
                }
            }

            if let taskPause = task.pausedUntil, taskPause > earliestStart {
                earliestStart = taskPause
            }
            if let globalPause = globalPauseUntil, globalPause > earliestStart {
                earliestStart = globalPause
            }
            if let deferred = task.deferredUntilDate, deferred > earliestStart {
                earliestStart = deferred
            }

            var cursor = advancePastVacationBreaks(
                date: clampToAwakeWindow(
                    date: earliestStart,
                    awakeStartMinutes: awakeStart,
                    awakeEndMinutes: awakeEnd,
                    calendar: calendar
                ),
                breaks: resolvedBreaks,
                awakeStartMinutes: awakeStart,
                awakeEndMinutes: awakeEnd,
                calendar: calendar
            )

            var seq = 1
            while cursor <= horizonEnd && seq <= 24 {
                candidates.append(
                    PlannedNagSlot(
                        taskID: task.id,
                        taskTitle: task.title,
                        roomTitle: task.room.title,
                        fireDate: cursor,
                        sequenceIndex: seq,
                        nagIntervalMinutes: task.nagIntervalMinutes,
                        estimatedMinutes: task.estimatedMinutes,
                        intensityTier: task.intensityTier,
                        firstStep: task.firstStep
                    )
                )
                seq += 1
                let nextRaw = cursor.addingTimeInterval(intervalSec)
                cursor = advancePastVacationBreaks(
                    date: clampToAwakeWindow(
                        date: nextRaw,
                        awakeStartMinutes: awakeStart,
                        awakeEndMinutes: awakeEnd,
                        calendar: calendar
                    ),
                    breaks: resolvedBreaks,
                    awakeStartMinutes: awakeStart,
                    awakeEndMinutes: awakeEnd,
                    calendar: calendar
                )
            }
        }

        // Schedule gentle weekly/semi-regular summary pings ("X chores open this week") for open `.flexibleWhenAble` chores
        var digestSlots: [PlannedNagSlot] = []
        if resolvedDigestConfig.isEnabled {
            let openFlexibleTasks = tasks.filter { task in
                guard !task.isArchived,
                      task.scheduleMode == .flexibleWhenAble,
                      task.remindersEnabled,
                      !task.isTaskPaused(at: now),
                      task.isActionable(forMemberID: activeMemberID, at: now) else {
                    return false
                }
                let snap = FreshnessCalculator.snapshot(for: task, now: now, activeVacationBreak: nil, calendar: calendar)
                return snap.isOpenFlexiblePickup
            }

            if let firstOpen = openFlexibleTasks.first {
                let bundledTitles = openFlexibleTasks.map(\.title)
                let totalMins = openFlexibleTasks.reduce(0) { $0 + $1.estimatedMinutes }
                let targetWeekdays = Set(resolvedDigestConfig.weekdays.isEmpty ? [2, 5] : resolvedDigestConfig.weekdays)
                let startOfToday = calendar.startOfDay(for: now)
                var digestSeq = 1

                for dayOffset in 0...7 where digestSlots.count < 4 {
                    guard let candidateDay = calendar.date(byAdding: .day, value: dayOffset, to: startOfToday) else { continue }
                    let weekday = calendar.component(.weekday, from: candidateDay)
                    guard targetWeekdays.contains(weekday) else { continue }

                    let minsFromMidnight = resolvedDigestConfig.hour * 60 + resolvedDigestConfig.minute
                    let rawFire = candidateDay.addingTimeInterval(Double(minsFromMidnight * 60))
                    guard rawFire > now.addingTimeInterval(60) else { continue }
                    if let globalPause = globalPauseUntil, rawFire < globalPause {
                        continue
                    }

                    let clampedFire = advancePastVacationBreaks(
                        date: clampToAwakeWindow(
                            date: rawFire,
                            awakeStartMinutes: awakeStart,
                            awakeEndMinutes: awakeEnd,
                            calendar: calendar
                        ),
                        breaks: resolvedBreaks,
                        awakeStartMinutes: awakeStart,
                        awakeEndMinutes: awakeEnd,
                        calendar: calendar
                    )

                    digestSlots.append(
                        PlannedNagSlot(
                            taskID: firstOpen.id,
                            taskTitle: firstOpen.title,
                            roomTitle: firstOpen.room.title,
                            fireDate: clampedFire,
                            sequenceIndex: digestSeq,
                            nagIntervalMinutes: 0,
                            estimatedMinutes: totalMins,
                            intensityTier: .gentlePings,
                            isWeeklyDigestSummary: true,
                            bundledTaskTitles: bundledTitles
                        )
                    )
                    digestSeq += 1
                }
            }
        }

        // Chronological sort so soonest alerts across ALL due tasks always get guaranteed slots in iOS's 64-slot queue
        candidates.sort { lhs, rhs in
            if abs(lhs.fireDate.timeIntervalSince(rhs.fireDate)) > 1 {
                return lhs.fireDate < rhs.fireDate
            }
            return lhs.intensityTier.rawValue > rhs.intensityTier.rawValue
        }

        let reservedForDigest = min(maxSlots, digestSlots.count)
        let perTaskBudget = max(0, maxSlots - reservedForDigest)
        var combined = Array(candidates.prefix(perTaskBudget)) + Array(digestSlots.prefix(reservedForDigest))
        combined.sort { $0.fireDate < $1.fireDate }
        return combined
    }

    /// Advances any notification fire time that lands inside an active or scheduled Vacation/Break window
    /// to the end of that break (clamped to the user's Awake Hours).
    public static func advancePastVacationBreaks(
        date: Date,
        breaks: [VacationBreakWindow],
        awakeStartMinutes: Int,
        awakeEndMinutes: Int,
        calendar: Calendar
    ) -> Date {
        var current = date
        var didAdvance = true
        var guardIterations = 0
        while didAdvance && guardIterations < 16 {
            didAdvance = false
            guardIterations += 1
            for brk in breaks {
                if current >= brk.startDate && current < brk.endDate {
                    current = clampToAwakeWindow(
                        date: brk.endDate,
                        awakeStartMinutes: awakeStartMinutes,
                        awakeEndMinutes: awakeEndMinutes,
                        calendar: calendar
                    )
                    didAdvance = true
                }
            }
        }
        return current
    }

    public static func clampToAwakeWindow(
        date: Date,
        awakeStartMinutes: Int,
        awakeEndMinutes: Int,
        calendar: Calendar
    ) -> Date {
        let dayStart = calendar.startOfDay(for: date)
        let minsFromMidnight = Int(date.timeIntervalSince(dayStart) / 60.0)

        if minsFromMidnight < awakeStartMinutes {
            return dayStart.addingTimeInterval(Double(awakeStartMinutes * 60))
        }
        if minsFromMidnight > awakeEndMinutes {
            let nextDay = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(86_400)
            return nextDay.addingTimeInterval(Double(awakeStartMinutes * 60))
        }
        return date
    }

    public static func notificationCopy(for slot: PlannedNagSlot) -> (title: String, body: String) {
        if slot.isWeeklyDigestSummary {
            let count = max(1, slot.bundledTaskTitles.count)
            let title = count == 1 ? "1 Chore Open This Week" : "\(count) Chores Open This Week"
            let previewTitles = (slot.bundledTaskTitles.isEmpty ? [slot.taskTitle] : Array(slot.bundledTaskTitles.prefix(3)))
                .joined(separator: ", ")
            let moreSuffix = count > 3 ? " +\(count - 3) more" : ""
            let body = "Pick up when able: \(previewTitles)\(moreSuffix) — tap to claim one or mark Done."
            return (title, body)
        }

        let title: String
        if slot.sequenceIndex == 1 {
            title = "Due Today: \(slot.taskTitle)"
        } else if slot.sequenceIndex <= 3 {
            title = "Quick one (\(slot.estimatedMinutes)m): \(slot.taskTitle)"
        } else {
            title = "\(slot.taskTitle) is still waiting — 2 min counts"
        }

        let intervalPhrase = ChoreTask.humanIntervalText(forMinutes: slot.nagIntervalMinutes, prefix: "Reminds every ")
        let stepPrefix = slot.firstStep.isEmpty ? "" : "▶ Start by: \(slot.firstStep) · "
        let body = "\(stepPrefix)\(slot.roomTitle) · ~\(slot.estimatedMinutes) min · \(intervalPhrase) until marked Done."
        return (title, body)
    }
}

@MainActor
public final class NagBudgetScheduler {
    public static let shared = NagBudgetScheduler()
    public private(set) var scheduledSlotCount: Int = 0

    private init() {}

    /// The notification center only exists inside an app or extension, not in unit tests.
    static var canAccessNotificationCenter: Bool {
        guard Bundle.main.bundleIdentifier != nil else { return false }
        let path = Bundle.main.bundlePath
        return path.hasSuffix(".app") || path.hasSuffix(".appex")
    }

    public func registerInteractiveCategories() {
        guard Self.canAccessNotificationCenter else { return }
        let center = UNUserNotificationCenter.current()
        let doneAction = UNNotificationAction(
            identifier: NagNotificationConstants.actionComplete,
            title: "✓ Mark Done",
            options: [.authenticationRequired]
        )
        let start2mAction = UNNotificationAction(
            identifier: NagNotificationConstants.actionStart2MinTimer,
            title: "▶ 2-Min Timer",
            options: [.foreground]
        )
        let snooze2hAction = UNNotificationAction(
            identifier: NagNotificationConstants.actionSnooze2Hours,
            title: "⏱ Later Today (2h)",
            options: []
        )
        let away3hAction = UNNotificationAction(
            identifier: NagNotificationConstants.actionAway3Hours,
            title: "🏠 Away 3h",
            options: []
        )

        let category = UNNotificationCategory(
            identifier: NagNotificationConstants.categoryIdentifier,
            actions: [doneAction, start2mAction, snooze2hAction, away3hAction],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )
        let timerCategory = UNNotificationCategory(
            identifier: NagNotificationConstants.timerCategoryIdentifier,
            actions: [
                UNNotificationAction(identifier: NagNotificationConstants.actionComplete, title: "Done", options: []),
                UNNotificationAction(identifier: NagNotificationConstants.actionExtendTimer, title: "5 more minutes", options: [])
            ],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([category, timerCategory])
    }

    public func requestNotificationAuthorization() async -> Bool {
        guard Self.canAccessNotificationCenter else { return false }
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(
                options: [.alert, .sound, .badge]
            )
            registerInteractiveCategories()
            return granted
        } catch {
            return false
        }
    }

    public func applySchedule(slots: [PlannedNagSlot], now: Date = .now, calendar: Calendar = .current) async {
        guard Self.canAccessNotificationCenter else {
            scheduledSlotCount = slots.count
            return
        }
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let existingNagIDs = pending
            .map(\.identifier)
            .filter { $0.hasPrefix(NagNotificationConstants.requestPrefix) }

        if !existingNagIDs.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: existingNagIDs)
        }

        var scheduled = 0
        for slot in slots where slot.fireDate > now.addingTimeInterval(5) {
            let copy = NagSlotPlanner.notificationCopy(for: slot)
            let content = UNMutableNotificationContent()
            content.title = copy.title
            content.body = copy.body
            content.sound = .default
            content.categoryIdentifier = NagNotificationConstants.categoryIdentifier
            content.interruptionLevel = slot.isWeeklyDigestSummary ? .active : .timeSensitive
            content.relevanceScore = slot.isWeeklyDigestSummary ? 0.55 : (slot.intensityTier == .cutoffSystemAlarm ? 1.0 : 0.85)
            content.userInfo = [
                "taskID": slot.taskID.uuidString,
                "sequenceIndex": slot.sequenceIndex,
                "isWeeklyDigestSummary": slot.isWeeklyDigestSummary
            ]

            let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: slot.fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(
                identifier: "\(NagNotificationConstants.requestPrefix)\(slot.id)",
                content: content,
                trigger: trigger
            )
            try? await center.add(request)
            scheduled += 1
        }
        scheduledSlotCount = scheduled
    }

    /// Fires a live demonstration Time-Sensitive notification in 3 seconds so users can test Lock Screen actions immediately.
    public func scheduleTestPing(for task: ChoreTask) async {
        guard Self.canAccessNotificationCenter else { return }
        registerInteractiveCategories()
        let content = UNMutableNotificationContent()
        content.title = "Persistent Ping Preview: \(task.title)"
        content.body = "Long-press this banner on your Lock Screen to test [✓ Mark Done], [⏸ Pause 1h], or [🏠 Away 3h]!"
        content.sound = .default
        content.categoryIdentifier = NagNotificationConstants.categoryIdentifier
        content.interruptionLevel = .timeSensitive
        content.userInfo = ["taskID": task.id.uuidString]

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)
        let req = UNNotificationRequest(
            identifier: "adhoused.test.\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )
        try? await UNUserNotificationCenter.current().add(req)
    }
}
