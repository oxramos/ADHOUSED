import ADHOUSEDCore
import Foundation

/// How the details of a typed chore are shown.
extension QuickAddDraft {
    /// The details worth showing. Those that make no difference for this chore are left out.
    func shownDetails(isShared: Bool) -> [Detail] {
        // Set days say when a chore comes up, and one without a deadline can be done right away.
        let hasFirstDue = scheduleMode == .rollingFromLastDone || stated.contains(.firstDue)
        // Chores without a deadline are only mentioned in the weekly summary.
        let hasReminders = scheduleMode != .flexibleWhenAble
        return [
            .schedule,
            .duration,
            .room,
            isShared ? .person : nil,
            hasFirstDue ? .firstDue : nil,
            hasReminders ? .reminder : nil
        ].compactMap { $0 }
    }

    /// The detail as it is now: "Every week", "15 min", "Kitchen".
    func summary(of detail: Detail) -> String {
        switch detail {
        case .schedule: scheduleSummary
        case .duration: ChorePhrase.duration(minutes: estimatedMinutes)
        case .room: room.title
        case .person: ownerSummary
        case .reminder: reminderSummary
        case .firstDue: firstDue.summary
        }
    }

    func symbolName(of detail: Detail) -> String {
        switch detail {
        case .schedule: "repeat"
        case .duration: "clock"
        case .room: room.symbolName
        case .person: wantsTakeTurns ? "arrow.left.arrow.right" : (memberName == nil ? "person.2.fill" : "person.fill")
        case .reminder: remindersEnabled ? reminderStyle.symbolName : "bell.slash.fill"
        case .firstDue: firstDue == .justDone ? "checkmark" : "calendar"
        }
    }

    private var ownerSummary: String {
        wantsTakeTurns ? AssignmentMode.alternating.title : memberName ?? AssignmentMode.anyone.title
    }

    private var reminderSummary: String {
        guard remindersEnabled else { return "No reminders" }
        return reminderStyle == .cutoffSystemAlarm ? "Alarm at \(TimeOfDay.text(alarmMinutes))" : reminderStyle.title
    }
}

extension QuickAddDraft.Detail {
    var title: String {
        switch self {
        case .schedule: "How often"
        case .duration: "How long"
        case .room: "Room"
        case .person: "Who does it"
        case .reminder: "Reminders"
        case .firstDue: "First time due"
        }
    }
}

private extension QuickAddDraft.FirstDue {
    var summary: String {
        switch self {
        case .today: "Due today"
        case .tomorrow: "Due tomorrow"
        case .thisWeekend: "Due this weekend"
        case .weekday(let day): "Due \(Calendar.current.weekdaySymbols[day - 1])"
        case .justDone: "Just done"
        }
    }
}
