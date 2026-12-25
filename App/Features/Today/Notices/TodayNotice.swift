import ADHOUSEDCore
import Foundation

/// The one message above the up next card. Only the first that applies is shown, so it stays worth reading.
enum TodayNotice: Equatable {
    case onBreak(VacationBreakWindow)
    case remindersPaused(until: Date)
    case remindersOff(ReminderObstacle)
    /// `isBack` after a few days away. Otherwise it's just a lot.
    case freshStart(ready: Int, isBack: Bool)
    case checkIn
    case rhythm(AdaptiveCadenceSuggestion)
}

extension TodayNotice {
    /// Until when the notices that someone closed stay away.
    struct Closed {
        var remindersUntil: Date
        var checkInUntil: Date
    }

    /// - Parameter notifications: What iOS allows, or `nil` when that isn't known yet.
    static func first(
        for home: HouseholdSnapshot,
        preferences: ADHOUSEDPreferences,
        filter: ChoreFilter,
        notifications: PermissionStatus.Access?,
        closed: Closed,
        calendar: Calendar = .current
    ) -> TodayNotice? {
        // The screen would look broken without the reason why nothing is due or nothing reminds anyone.
        if let window = preferences.activeVacationBreak(at: home.now) { return .onBreak(window) }
        if let until = home.household?.awayPauseUntil, until > home.now { return .remindersPaused(until: until) }

        // Everything else can wait while someone looks at one chore, or at one room.
        guard !preferences.quietModeEnabled else { return nil }
        if home.now >= closed.remindersUntil,
           let obstacle = reminderObstacle(in: home, notifications: notifications, calendar: calendar) {
            return .remindersOff(obstacle)
        }
        guard !filter.isActive else { return nil }
        return freshStart(in: home, preferences: preferences, calendar: calendar)
            ?? checkIn(in: home, closed: closed, calendar: calendar)
            ?? rhythm(in: home)
    }

    // MARK: - Pieces

    private static func reminderObstacle(
        in home: HouseholdSnapshot,
        notifications: PermissionStatus.Access?,
        calendar: Calendar
    ) -> ReminderObstacle? {
        guard home.chores.contains(where: { $0.chore.remindersEnabled && !$0.chore.isFlexibleWhenAble }) else {
            return nil
        }
        switch notifications {
        case .denied:
            return .notificationsOff
        case .notAsked:
            // Setup asked on the first day. Asking again the same day would be pushy.
            let isFirstDay = home.household.map { calendar.isDate($0.createdAt, inSameDayAs: home.now) } ?? true
            return isFirstDay ? nil : .notificationsNotAsked
        case .allowed, nil:
            return nil
        }
    }

    private static func freshStart(
        in home: HouseholdSnapshot,
        preferences: ADHOUSEDPreferences,
        calendar: Calendar
    ) -> TodayNotice? {
        guard home.now >= preferences.freshStartDismissedUntil ?? .distantPast else { return nil }
        let ready = home.dueForMe
        // The first few stay today and so does anything with an alarm, so there has to be something left to move.
        let canMove = ready.dropFirst(freshStartKeeps).contains { $0.chore.intensityTier != .cutoffSystemAlarm }
        let daysAway = preferences.previousAppOpenedAt.map { opened in
            calendar.dateComponents(
                [.day],
                from: calendar.startOfDay(for: opened),
                to: calendar.startOfDay(for: home.now)
            ).day ?? 0
        } ?? 0
        // Someone who checked in has already decided how much today holds.
        let isALot = ready.count >= 6 && home.capacity == nil
        return canMove && (daysAway >= 3 || isALot) ? .freshStart(ready: ready.count, isBack: daysAway >= 3) : nil
    }

    private static func checkIn(in home: HouseholdSnapshot, closed: Closed, calendar: Calendar) -> TodayNotice? {
        let isMorning = calendar.component(.hour, from: home.now) < 12
        let isWorthAsking = home.capacity == nil && home.remaining.count > 3
        return isMorning && isWorthAsking && home.now >= closed.checkInUntil ? .checkIn : nil
    }

    private static func rhythm(in home: HouseholdSnapshot) -> TodayNotice? {
        home.chores.lazy
            .filter { home.isMine($0) && !$0.isSettling }
            .compactMap { home.cadenceSuggestions[$0.id] }
            .first
            .map(TodayNotice.rhythm)
    }

    /// How many chores "Fresh start" leaves for today.
    static let freshStartKeeps = 2
}
