import Foundation

/// What shapes the reminders of the next days besides the chores themselves.
struct ReminderOptions {
    var weeklySummary = OpenChoresDigestConfig()
    /// Due today, but more than today's check-in left room for.
    var setAsideToday: Set<UUID> = []
    /// Combines reminders for different chores that come within a few minutes of each other.
    var groupsNearby = false
    var alarms: [PlannedChoreAlarm] = []
    /// Without permission to ring, a notification takes an alarm's place.
    var alarmsCanRing = true
    /// A Live Activity that is going to announce these chores by itself. A reminder at the same moment would be one
    /// too many.
    var announcement: MorningAnnouncement?
    var onTimer: ChoreOnTimer?
    var maxSlots = NagNotificationConstants.maxBudgetSlots
    var horizonHours = 36
    /// How many days after the horizon still get one reminder in the morning, so that a few days without opening the
    /// app don't turn into silence.
    var morningOnlyDays = 0
}

struct MorningAnnouncement: Equatable, Sendable {
    let date: Date
    let choreIDs: Set<UUID>
}

/// A chore that someone is working on, until its timer runs out.
struct ChoreOnTimer: Equatable, Sendable {
    let choreID: UUID
    let end: Date
}

/// Turns chores into planned notifications. A chore's reminders are counted from the beginning of each day, or from the
/// moment it is back from a pause, and never from the moment the plan is made. Making the same plan again a minute
/// later therefore gives the same times.
struct ReminderPlanner {
    let chores: [ChoreTask]
    let due: DueCalendar
    let options: ReminderOptions

    /// Reminders for different chores this close together become one.
    static let nearby: TimeInterval = 20 * 60
    private static let quickMinutes = 10
    private static let shortestInterval = 15
    private static let mostMorningOnlyReminders = 8

    func slots() -> [PlannedNagSlot] {
        let horizon = due.now.addingTimeInterval(Double(options.horizonHours) * 3600)
        let lastDay = dayOffset(of: horizon) + options.morningOnlyDays
        let days = (0...lastDay).map(choresDue(onDay:))

        let reminders = days.flatMap { reminders(for: $0, until: horizon) }
        let extras = Array((alarmStandIns() + weeklySummaries()).prefix(options.maxSlots))
        // The days after the horizon keep their few places even when the first day alone could fill all of them.
        let later = reminders.filter { $0.fireDate > horizon }.prefix(Self.mostMorningOnlyReminders)
        let room = max(0, options.maxSlots - extras.count - later.count)
        let soon = reminders.filter { $0.fireDate <= horizon }.prefix(room)
        return (soon + later + extras).sorted { $0.fireDate < $1.fireDate }
    }

    /// The first three reminders come at the chosen interval. When none of them got an answer, the gap doubles.
    static func times(in window: DateInterval, every interval: TimeInterval) -> [Date] {
        var times: [Date] = []
        var next = window.start
        while next <= window.end {
            times.append(next)
            next += times.count < 3 ? interval : interval * 2
        }
        return times
    }

    // MARK: Chores due on a day

    private struct DueChore {
        let chore: ChoreTask
        let windows: [DateInterval]
    }

    private func choresDue(onDay offset: Int) -> [DueChore] {
        let day = due.day(offset)
        return chores.compactMap { chore in
            guard offset > 0 || !options.setAsideToday.contains(chore.id) else { return nil }
            let windows = due.reminderWindows(for: chore, on: day, interval: interval(of: chore))
                .filter { $0.end > due.now && due.isDue(chore, at: max($0.start, due.now)) }
            return windows.isEmpty ? nil : DueChore(chore: chore, windows: windows)
        }
    }

    private func dueCount(at date: Date, among dueChores: [DueChore]) -> Int {
        dueChores.count { $0.windows.contains { $0.start <= date } }
    }

    private func dayOffset(of date: Date) -> Int {
        max(0, due.calendar.dateComponents([.day], from: due.day(0), to: date).day ?? 0)
    }

    private func interval(of chore: ChoreTask) -> TimeInterval {
        Double(max(Self.shortestInterval, chore.nagIntervalMinutes)) * 60
    }

    // MARK: Reminders

    /// A reminder for one chore, before reminders that come close together are combined.
    private struct Candidate {
        let chore: ChoreTask
        let date: Date
        /// The chore is put off until then, so its reminder can't join one that comes earlier.
        let notBefore: Date
        let turn: Int
        let isFirstOfDay: Bool

        var importance: Int {
            switch chore.intensityTier {
            case .gentlePings: 0
            case .stickyLiveActivity: 1
            case .cutoffSystemAlarm: 2
            }
        }
    }

    private func reminders(for dueChores: [DueChore], until horizon: Date) -> [PlannedNagSlot] {
        // Reminders that already went out today are planned along, because they decide which later ones they covered.
        let candidates = dueChores
            .filter(\.chore.remindersEnabled)
            .flatMap(candidates(for:))
            .filter { ($0.date <= horizon || options.morningOnlyDays > 0 && $0.isFirstOfDay) && !isSaidOtherwise($0) }
            .sorted { lhs, rhs in
                if lhs.date != rhs.date { return lhs.date < rhs.date }
                if lhs.importance != rhs.importance { return lhs.importance > rhs.importance }
                if lhs.chore.estimatedMinutes != rhs.chore.estimatedMinutes {
                    return lhs.chore.estimatedMinutes < rhs.chore.estimatedMinutes
                }
                return lhs.chore.title < rhs.chore.title
            }
        let groups = options.groupsNearby ? grouped(candidates) : candidates.map { [$0] }
        return groups
            .filter { $0[0].date > due.now }
            .map { slot(for: $0, dueCount: dueCount(at: $0[0].date, among: dueChores)) }
    }

    private func candidates(for dueChore: DueChore) -> [Candidate] {
        dueChore.windows.enumerated().flatMap { position, window in
            Self.times(in: window, every: interval(of: dueChore.chore)).enumerated().map { index, date in
                Candidate(
                    chore: dueChore.chore,
                    date: date,
                    notBefore: window.start,
                    turn: index + 1,
                    isFirstOfDay: position == 0 && index == 0
                )
            }
        }
    }

    /// The Live Activity that starts in the morning, the chore's timer or its alarm already speaks up around then. That
    /// holds after the alarm has rung as well, because silencing it brings a question a little later.
    private func isSaidOtherwise(_ candidate: Candidate) -> Bool {
        let chore = candidate.chore
        if let work = options.onTimer, work.choreID == chore.id, candidate.date < work.end { return true }
        if let announcement = options.announcement,
           announcement.date == candidate.date, announcement.choreIDs.contains(chore.id) {
            return true
        }
        guard chore.intensityTier == .cutoffSystemAlarm else { return false }
        let alarmTimes = options.alarms.filter { $0.choreID == chore.id }.map(\.date)
            + [due.hours.time(chore.alarmCutoffMinutes, on: candidate.date)]
        return alarmTimes.contains { abs($0.timeIntervalSince(candidate.date)) < Self.nearby }
    }

    private func grouped(_ candidates: [Candidate]) -> [[Candidate]] {
        candidates.reduce(into: []) { groups, candidate in
            if let first = groups.last?.first,
               candidate.date.timeIntervalSince(first.date) < Self.nearby,
               candidate.notBefore <= first.date,
               groups.last?.contains(where: { $0.chore.id == candidate.chore.id }) == false {
                groups[groups.count - 1].append(candidate)
            } else {
                groups.append([candidate])
            }
        }
    }

    private func slot(for group: [Candidate], dueCount: Int) -> PlannedNagSlot {
        let first = group[0]
        let isGroup = group.count > 1
        return PlannedNagSlot(
            taskID: first.chore.id,
            taskTitle: first.chore.title,
            roomTitle: first.chore.room.title,
            fireDate: first.date,
            sequenceIndex: first.turn,
            nagIntervalMinutes: first.chore.nagIntervalMinutes,
            estimatedMinutes: group.reduce(0) { $0 + $1.chore.estimatedMinutes },
            intensityTier: (group.max { $0.importance < $1.importance } ?? first).chore.intensityTier,
            bundledTaskTitles: isGroup ? group.map(\.chore.title) : [],
            firstStep: first.chore.firstStep,
            bundledTaskIDs: isGroup ? group.map(\.chore.id) : [],
            isQuickBundle: isGroup && group.allSatisfy { $0.chore.estimatedMinutes <= Self.quickMinutes },
            dueCount: dueCount
        )
    }

    // MARK: Alarms that can't ring

    private func alarmStandIns() -> [PlannedNagSlot] {
        guard !options.alarmsCanRing else { return [] }
        return options.alarms.compactMap { alarm in
            guard let chore = chores.first(where: { $0.id == alarm.choreID }) else { return nil }
            return PlannedNagSlot(
                taskID: chore.id,
                taskTitle: chore.title,
                roomTitle: chore.room.title,
                fireDate: alarm.date,
                sequenceIndex: 1,
                nagIntervalMinutes: chore.nagIntervalMinutes,
                estimatedMinutes: chore.estimatedMinutes,
                intensityTier: .cutoffSystemAlarm,
                firstStep: chore.firstStep,
                isAlarmTime: true,
                dueCount: dueCount(at: alarm.date, among: choresDue(onDay: dayOffset(of: alarm.date)))
            )
        }
    }

    // MARK: Weekly summary

    /// Chores for "whenever you can" never get reminders of their own, only a line on the chosen days.
    private func weeklySummaries() -> [PlannedNagSlot] {
        guard options.weeklySummary.isEnabled else { return [] }
        let weekdays = Set(options.weeklySummary.weekdays)
        let time = options.weeklySummary.hour * 60 + options.weeklySummary.minute
        let slots = (0...7).compactMap { offset -> PlannedNagSlot? in
            let day = due.day(offset)
            guard weekdays.contains(due.calendar.component(.weekday, from: day)) else { return nil }
            let date = due.hours.next(from: due.hours.time(time, on: day))
            guard date > due.now, due.pauseEnd(at: date) == nil else { return nil }
            let open = chores.filter { $0.remindersEnabled && due.isOpenWheneverYouCan($0, at: date) }
            guard let first = open.first else { return nil }
            return PlannedNagSlot(
                taskID: first.id,
                taskTitle: first.title,
                roomTitle: first.room.title,
                fireDate: date,
                sequenceIndex: offset + 1,
                nagIntervalMinutes: 0,
                estimatedMinutes: open.reduce(0) { $0 + $1.estimatedMinutes },
                intensityTier: .gentlePings,
                isWeeklyDigestSummary: true,
                bundledTaskTitles: open.map(\.title),
                bundledTaskIDs: open.map(\.id),
                dueCount: dueCount(at: date, among: choresDue(onDay: dayOffset(of: date)))
            )
        }
        return Array(slots.prefix(4))
    }
}
