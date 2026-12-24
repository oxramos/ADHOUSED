import Foundation
import SwiftData

/// Breaks: times when nothing is due and nobody is reminded.
///
/// Breaks live in the shared settings and chores in the database. Chores are always saved first. If that fails, the
/// break stays and nothing is lost.
public extension TaskActionService {
    /// Plans a break, or changes the one with the same id.
    @discardableResult
    static func scheduleVacationBreak(
        _ window: VacationBreakWindow,
        in context: ModelContext,
        preferences: ADHOUSEDPreferences = .shared,
        now: Date = .now
    ) throws -> VacationBreakWindow {
        try reconcileElapsedVacationBreaks(in: context, preferences: preferences, now: now)
        if let home = try home(in: context) {
            try save(in: context) {
                clearPause(copiedFrom: preferences.vacationBreaks.filter { $0.id == window.id }, on: home)
                home.noteEdit(at: now)
            }
        }
        preferences.vacationBreaks = (preferences.vacationBreaks.filter { $0.id != window.id } + [window])
            .sorted { $0.startDate < $1.startDate }
        awaitableReconcileAndReloadWidgets(in: context, now: now)
        return window
    }

    /// Takes a break off the list. If it's on, it ends now and chores carry on from where they were.
    static func removeVacationBreak(
        id: UUID,
        in context: ModelContext,
        preferences: ADHOUSEDPreferences = .shared,
        now: Date = .now
    ) throws {
        try endBreaks(in: context, preferences: preferences, now: now) { $0.id == id }
    }

    /// Ends the break that's on. Chores that waited carry on from where they were.
    static func endActiveVacationBreakEarly(
        in context: ModelContext,
        preferences: ADHOUSEDPreferences = .shared,
        now: Date = .now
    ) throws {
        try endBreaks(in: context, preferences: preferences, now: now) { $0.isActive(at: now) }
    }

    /// Turns reminders back on, whether a break or a pause for the whole home had stopped them.
    static func clearAwayPause(
        in context: ModelContext,
        preferences: ADHOUSEDPreferences = .shared,
        now: Date = .now
    ) throws {
        try endBreaks(
            in: context,
            preferences: preferences,
            now: now,
            where: { $0.isActive(at: now) },
            alsoChanging: { $0.awayPauseUntil = nil }
        )
    }

    /// Lets chores carry on after breaks that are over, and takes those breaks off the list. Doesn't count as an edit,
    /// because every iPhone in a shared home does the same by itself.
    static func reconcileElapsedVacationBreaks(
        in context: ModelContext,
        preferences: ADHOUSEDPreferences = .shared,
        now: Date = .now
    ) throws {
        let over = preferences.vacationBreaks.filter { $0.endDate <= now }
        guard !over.isEmpty else { return }
        let others = preferences.vacationBreaks.filter { $0.endDate > now }
        try save(in: context) { try carryOn(after: over, besides: others, in: context, now: now) }
        preferences.vacationBreaks = others
    }

    // MARK: Pieces

    private static func endBreaks(
        in context: ModelContext,
        preferences: ADHOUSEDPreferences,
        now: Date,
        where isMeant: (VacationBreakWindow) -> Bool,
        alsoChanging change: (Household) -> Void = { _ in }
    ) throws {
        try reconcileElapsedVacationBreaks(in: context, preferences: preferences, now: now)
        let ended = preferences.vacationBreaks.filter(isMeant)
        let others = preferences.vacationBreaks.filter { !isMeant($0) }
        let home = try home(in: context)
        try save(in: context) {
            try carryOn(after: ended, besides: others, in: context, now: now)
            if let home {
                clearPause(copiedFrom: ended, on: home)
                change(home)
                home.noteEdit(at: now)
            }
        }
        preferences.vacationBreaks = others
        awaitableReconcileAndReloadWidgets(in: context, now: now)
    }

    /// Version 1 copied the end of a break into the pause for the whole home, which has to go together with it.
    private static func clearPause(copiedFrom breaks: [VacationBreakWindow], on home: Household) {
        guard let pauseEnd = home.awayPauseUntil else { return }
        if breaks.contains(where: { abs($0.endDate.timeIntervalSince(pauseEnd)) < 1 }) { home.awayPauseUntil = nil }
    }

    /// Moves chores with an interval on by as long as they waited.
    private static func carryOn(
        after breaks: [VacationBreakWindow],
        besides others: [VacationBreakWindow],
        in context: ModelContext,
        now: Date,
        calendar: Calendar = .current
    ) throws {
        let chores = try context.fetch(FetchDescriptor<ChoreTask>())
            .filter { !$0.isArchived && $0.scheduleMode == .rollingFromLastDone }
        for stretch in BreakTime.stretches(of: breaks, besides: others, until: now) {
            for chore in chores {
                if let anchor = chore.effectiveFreshnessAnchor {
                    guard anchor < stretch.end else { continue }
                    chore.freshnessAnchorDate = BreakTime.anchor(anchor, after: stretch, calendar: calendar)
                } else if chore.createdAt <= stretch.start {
                    // Never done, so it was due when the break began. It's due again when the break ends.
                    chore.freshnessAnchorDate = calendar.date(byAdding: .day, value: -chore.intervalDays, to: stretch.end)
                }
            }
        }
    }
}
