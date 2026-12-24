import ADHOUSEDCore
import Foundation

/// The draft in words, for the editor's folded rows and the details sheet.
extension ChoreDraft {
    /// "Next due tomorrow, then every 3 days". Worked out on a copy of the chore with the code that also runs when
    /// saving, so what it says is what happens.
    func outlook(
        for chore: ChoreTask?,
        changedFrom original: ChoreDraft?,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> String {
        let copy = ChoreTask(householdID: UUID(), title: title, createdAt: chore?.createdAt ?? now)
        if let chore {
            copy.lastCompletedAt = chore.lastCompletedAt
            copy.freshnessAnchorDate = chore.freshnessAnchorDate
            copy.deferredUntilDate = chore.deferredUntilDate
            copy.pausedUntil = chore.pausedUntil
        }
        apply(to: copy, changedFrom: original, now: now, calendar: calendar)

        let freshness = FreshnessCalculator.snapshot(for: copy, now: now, calendar: calendar)
        let next = ChorePhrase.moment(freshness.dueDate, now: now, calendar: calendar)
        if copy.isFlexibleWhenAble {
            let start = freshness.isOpenFlexiblePickup ? "right away" : next
            return "Comes up \(start), then about \(schedule.interval.title.midSentence)."
        }
        let rhythm = ChorePhrase.schedule(for: copy, calendar: calendar).midSentence
        guard freshness.isActionableToday else { return "Next due \(next), then \(rhythm)." }
        return "\(freshness.stage == .needsAttentionNow ? "Due now" : "Due today"), then \(rhythm)."
    }

    /// "Gentle, every hour", "Alarm at 8:00 PM" or "Off".
    var reminderSummary: String {
        guard reminders.isOn else { return "Off" }
        if schedule.mode == .flexibleWhenAble { return "In the weekly summary" }
        if reminders.style == .cutoffSystemAlarm { return "Alarm at \(TimeOfDay.text(reminders.alarmMinutes))" }
        return "\(reminders.style.title), \(Self.reminderInterval(reminders.intervalMinutes).midSentence)"
    }

    /// "Every 30 minutes", "Every hour", "Every 2 hours".
    static func reminderInterval(_ minutes: Int) -> String {
        switch minutes {
        case 60: "Every hour"
        case let minutes where minutes.isMultiple(of: 60): "Every \(minutes / 60) hours"
        default: "Every \(FocusTimerFormat.minutes(minutes))"
        }
    }

    /// "Anyone", "Sam", or "You, then Sam" for people who take turns.
    func ownerSummary(in home: HouseholdSnapshot) -> String {
        let names = owner.memberIDs.compactMap { home.member($0) }.map { person in
            person.id == home.activeMember?.id ? "You" : person.displayName
        }
        return names.isEmpty ? AssignmentMode.anyone.title : names.joined(separator: ", then ")
    }

    /// "None yet", "1 step" or "4 steps".
    var stepSummary: String {
        let draft = tidied
        return switch draft.steps.count + (draft.firstStep.isEmpty ? 0 : 1) {
        case 0: "None yet"
        case 1: "1 step"
        case let count: "\(count) steps"
        }
    }

    /// "Not yet", "Not yet, first due tomorrow", "Yesterday" or "December 4".
    func startSummary(now: Date = .now, calendar: Calendar = .current) -> String {
        if let lastDone = start.lastDone { return ChoreDay.name(lastDone, now: now, calendar: calendar) }
        guard schedule.mode != .fixedCalendar, let firstDue = start.firstDue else { return "Not yet" }
        return "Not yet, first due \(ChorePhrase.moment(firstDue, now: now, calendar: calendar))"
    }
}
