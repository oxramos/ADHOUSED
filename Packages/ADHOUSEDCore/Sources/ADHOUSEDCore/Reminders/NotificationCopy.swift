import Foundation

/// The words in notifications. A reminder is the chore's name and one short, kind line. Lines rotate with the slot, so
/// the same reminder always reads the same, and nothing ever mentions how many reminders came before it.
enum NotificationCopy {
    typealias Copy = (title: String, body: String)

    static func reminder(for slot: PlannedNagSlot, calendar: Calendar = .current) -> Copy {
        if slot.isWeeklyDigestSummary { return weeklySummary(slot) }
        if slot.isGroup { return group(slot, calendar: calendar) }
        if slot.isAlarmTime { return (slot.taskTitle, "This is the time you picked for it.") }
        return (slot.taskTitle, line(for: slot, calendar: calendar))
    }

    /// Sent a while after someone silenced a chore's alarm.
    static func checkIn(on choreTitle: String) -> Copy {
        (choreTitle, "Did it get done? If not, now still works.")
    }

    static func timeIsUp(on choreTitle: String) -> Copy {
        ("Time's up", "\(choreTitle): done, or a little longer?")
    }

    static let saveFailure: Copy = ("That didn't save", "Open ADHOUSED and try again.")

    /// Announces the Live Activity that starts by itself in the morning. It is written the day before, so it doesn't
    /// say anything that could change overnight.
    static let morning: Copy = ("Today's chores", "They're on your Lock Screen, one at a time.")

    // MARK: One chore

    /// How to begin comes first, then how little time it takes, then why now is a good moment.
    private static func line(for slot: PlannedNagSlot, calendar: Calendar) -> String {
        let step = slot.firstStep.trimmingCharacters(in: .whitespacesAndNewlines)
        let turn = max(0, slot.sequenceIndex - 1)
        // Different lines on different days, also for someone who only ever sees the first reminder.
        let day = calendar.ordinality(of: .day, in: .era, for: slot.fireDate) ?? 0
        switch turn % 3 {
        case 0 where !step.isEmpty:
            return pick(from: ["Start with: \(step)", "First step: \(step)", "Begin here: \(step)"], day)
        case 0, 1:
            return pick(from: durationLines(minutes: slot.estimatedMinutes), day + turn)
        default:
            return pick(from: timeOfDayLines(hour: calendar.component(.hour, from: slot.fireDate)), day + turn / 3)
        }
    }

    private static func durationLines(minutes: Int) -> [String] {
        let length = ChorePhrase.spokenDuration(minutes: max(1, minutes))
        if minutes > 15 {
            return [
                "It takes about \(length), and five is enough to get going.",
                "Even five minutes of it helps.",
                "It takes about \(length), and doing part of it counts."
            ]
        }
        return [
            "It takes about \(length).",
            "About \(length), and then it's off your mind.",
            "\(length) is all it needs."
        ]
    }

    private static func timeOfDayLines(hour: Int) -> [String] {
        switch hour {
        case ..<11: ["A small win to start the day with.", "Doing it now keeps the rest of the day free."]
        case 11..<14: ["The middle of the day is a good time for it.", "Do it now and the afternoon is yours."]
        case 14..<17: ["A good moment to stretch your legs.", "Do it now and the evening is yours."]
        default: ["Do it now and tomorrow starts easier.", "Once it's done, the evening is yours."]
        }
    }

    // MARK: Several chores

    private static func group(_ slot: PlannedNagSlot, calendar: Calendar) -> Copy {
        let count = slot.bundledTaskIDs.count
        let title = slot.isQuickBundle ? "\(count) quick ones" : "\(ChorePhrase.chores(count)) for today"
        let names = names(slot.bundledTaskTitles)
        let length = ChorePhrase.spokenDuration(minutes: max(1, slot.estimatedMinutes))
        let day = calendar.ordinality(of: .day, in: .era, for: slot.fireDate) ?? 0
        let lines = slot.isQuickBundle
            ? ["\(names). About \(length) in all.", "\(names). Start with whichever is closest."]
            : ["\(names). One is plenty to begin with.", "\(names). Start with the smallest one."]
        return (title, pick(from: lines, day + slot.sequenceIndex))
    }

    private static func weeklySummary(_ slot: PlannedNagSlot) -> Copy {
        let titles = slot.bundledTaskTitles.isEmpty ? [slot.taskTitle] : slot.bundledTaskTitles
        let ending = titles.count == 1 ? "No rush." : "Any of them will do."
        return ("\(ChorePhrase.chores(titles.count)) for whenever you can", "\(names(titles)). \(ending)")
    }

    /// Up to four names, or three and how many more there are.
    private static func names(_ titles: [String]) -> String {
        let shown = titles.count > 4 ? titles.prefix(3) + ["\(titles.count - 3) more"] : titles[...]
        return shown.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.formatted(.list(type: .and))
    }

    private static func pick(from lines: [String], _ index: Int) -> String {
        lines[index % lines.count]
    }
}
