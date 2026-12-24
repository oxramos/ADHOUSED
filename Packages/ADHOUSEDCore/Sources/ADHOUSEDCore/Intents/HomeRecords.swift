import Foundation
import SwiftData

/// What widgets, controls and intents need to know about the home, read from the shared database in one go.
@MainActor
struct HomeRecords {
    /// Every chore that isn't put away.
    let chores: [ChoreTask]
    let members: [HouseholdMember]
    let household: Household?
    /// The person using this phone.
    let activeMember: HouseholdMember?
    /// Records only work for as long as the context they came from is around.
    let context: ModelContext

    init(in context: ModelContext) throws {
        self.context = context
        chores = try context.fetch(FetchDescriptor<ChoreTask>()).filter { !$0.isArchived }
        members = try TaskActionService.people(in: context)
        household = try TaskActionService.home(in: context)
        let activeID = ADHOUSEDPreferences.shared.activeMemberID
        activeMember = members.first { $0.id == activeID } ?? members.first
    }

    /// Today's check-in, with what this person has done since taken off the time.
    func capacity(at now: Date) -> DailyCapacity? {
        guard let capacity = ADHOUSEDPreferences.shared.activeDailyCapacity(at: now) else { return nil }
        let start = capacity.checkedInAt
        let history = try? context.fetch(
            FetchDescriptor<CompletionRecord>(predicate: #Predicate { $0.completedAt >= start && $0.completedAt <= now })
        )
        return capacity.counting(history ?? [], by: members.count > 1 ? activeMember?.id : nil, of: chores)
    }

    /// When reminders for the whole home start again, whether a pause or a break stopped them. `nil` while they are on.
    func remindersReturn(at now: Date) -> Date? {
        [household?.awayPauseUntil, ADHOUSEDPreferences.shared.activeVacationBreak(at: now)?.endDate]
            .compactMap { $0 }
            .filter { $0 > now }
            .max()
    }

    /// After a break chores carry on from where they were. The app writes that down the next time it runs. Until then
    /// this moves them for a look at the home at `date`. Nothing of that is ever saved.
    func afterBreaks<Value>(at date: Date, _ look: () throws -> Value) rethrows -> Value {
        let breaks = ADHOUSEDPreferences.shared.vacationBreaks
        let stretches = BreakTime.stretches(
            of: breaks.filter { $0.endDate <= date },
            besides: breaks.filter { $0.endDate > date },
            until: date
        )
        guard !stretches.isEmpty else { return try look() }

        let moving = chores.filter { $0.scheduleMode == .rollingFromLastDone }
        let anchors = moving.map(\.freshnessAnchorDate)
        defer { for (chore, anchor) in zip(moving, anchors) { chore.freshnessAnchorDate = anchor } }
        for chore in moving {
            for stretch in stretches { chore.carryOn(after: stretch) }
        }
        return try look()
    }

    /// Everyone sees every chore in a home of one.
    func isMine(_ chore: ChoreTask, at now: Date) -> Bool {
        members.count < 2 || chore.isActionable(forMemberID: activeMember?.id, at: now)
    }

    /// Whose turn a chore is, when that's someone other than the person using this phone.
    func otherOwner(of chore: ChoreTask, at now: Date) -> HouseholdMember? {
        guard members.count > 1, let ownerID = chore.responsibleMemberID(at: now), ownerID != activeMember?.id else {
            return nil
        }
        return members.first { $0.id == ownerID }
    }
}

private extension ChoreTask {
    /// The same as `TaskActionService` does to every chore when a break is over.
    func carryOn(after stretch: DateInterval, calendar: Calendar = .current) {
        if let anchor = effectiveFreshnessAnchor {
            guard anchor < stretch.end else { return }
            freshnessAnchorDate = BreakTime.anchor(anchor, after: stretch, calendar: calendar)
        } else if createdAt <= stretch.start {
            // Never done, so it was due when the break began, and it's due again when the break ends.
            freshnessAnchorDate = calendar.date(byAdding: .day, value: -intervalDays, to: stretch.end)
        }
    }
}
