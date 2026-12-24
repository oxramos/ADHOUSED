import ADHOUSEDCore
import Foundation

/// What tomorrow holds, and which of it would be a good one to get out of the way today.
struct TomorrowPreview {
    let count: Int
    let minutes: Int
    let headStart: ChoreItem?

    init(home: HouseholdSnapshot, calendar: Calendar = .current) {
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: home.now)) ?? home.now
        // Any time of day would do. Noon stays clear of the hour that's skipped or repeated twice a year.
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: tomorrow) ?? tomorrow
        let due = home.chores
            .filter { !home.isShared || $0.chore.isActionable(forMemberID: home.activeMember?.id, at: noon) }
            .map { ChoreItem(chore: $0.chore, freshness: FreshnessCalculator.snapshot(for: $0.chore, now: noon)) }
            .filter(\.freshness.isActionableToday)
        count = due.count
        minutes = due.reduce(0) { $0 + max(1, $1.chore.estimatedMinutes) }

        // Not what was already done or put off today, and not what is due today anyway.
        let early = due.filter { item in
            let chore = item.chore
            let wasDoneToday = chore.lastCompletedAt.map { calendar.isDate($0, inSameDayAs: home.now) } ?? false
            // "Fresh start" moves chores without counting it as putting them off.
            let isPutOff = chore.isTaskPaused(at: home.now)
                || (chore.deferralCount > 0 && (chore.deferredUntilDate ?? .distantPast) > home.now)
            return !wasDoneToday && !isPutOff && home.item(for: item.id)?.freshness.isActionableToday == false
        }
        headStart = home.bestChore(among: early, for: home.capacity)
    }

    /// "Tomorrow: 3 chores, about 20 minutes".
    var sentence: String {
        count == 0
            ? "Nothing is due tomorrow."
            : "Tomorrow: \(ChorePhrase.chores(count)), about \(ChorePhrase.roughDuration(minutes: minutes))"
    }
}
