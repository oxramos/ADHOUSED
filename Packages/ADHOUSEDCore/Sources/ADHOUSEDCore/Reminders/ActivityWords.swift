import Foundation

/// What a Live Activity says: a headline, and a few facts in a line below it.
struct ActivityWords: Equatable, Sendable {
    let title: String
    let facts: [String]
    /// The facts written out for VoiceOver.
    let spokenFacts: String

    init(_ title: String, facts: [String] = [], spokenFacts: String? = nil) {
        self.title = title
        self.facts = facts
        self.spokenFacts = spokenFacts ?? facts.joined(separator: ", ")
    }
}

extension TodayActivityState {
    func words(for phase: Phase, now: Date = .now, calendar: Calendar = .current) -> ActivityWords {
        switch phase {
        case .chore(let chore, _) where isOnTimer:
            ActivityWords(chore.title, facts: ["On the timer now"])
        case .chore(let chore, _):
            ActivityWords(chore.title, facts: chore.facts, spokenFacts: chore.spokenFacts)
        case .waiting(let chore, let date, _):
            ActivityWords(chore.title, facts: ["Back " + ChorePhrase.moment(date, now: now, calendar: calendar)])
        case .paused(let date):
            ActivityWords(
                "Paused until \(date.formatted(date: .omitted, time: .shortened))",
                facts: ["\(ChorePhrase.chores(remainingCount)) will be waiting."]
            )
        case .allDone:
            ActivityWords(
                "All done for today",
                facts: ["\(ChorePhrase.chores(doneCount)) done. The rest of the day is yours."]
            )
        case .dayOver:
            ActivityWords("That's it for today", facts: ["The rest can wait until tomorrow."])
        }
    }

    /// The same in fewer words. A watch has no room for a sentence, and in a car nobody should have to read one.
    func shortWords(for phase: Phase, now: Date = .now, calendar: Calendar = .current) -> ActivityWords {
        let words = words(for: phase, now: now, calendar: calendar)
        switch phase {
        case .chore where isOnTimer:
            return ActivityWords(words.title, facts: ["On the timer"])
        case .chore(let chore, _):
            return ActivityWords(
                words.title,
                facts: [ChorePhrase.duration(minutes: chore.minutes), "\(remainingCount) left"],
                spokenFacts: "\(ChorePhrase.spokenDuration(minutes: chore.minutes)), \(remainingCount) left"
            )
        case .waiting(_, let date, _):
            return ActivityWords(
                words.title,
                facts: ["At \(date.formatted(date: .omitted, time: .shortened))"],
                spokenFacts: words.spokenFacts
            )
        case .paused(let date):
            return ActivityWords("Paused", facts: ["Until \(date.formatted(date: .omitted, time: .shortened))"])
        case .allDone:
            return ActivityWords(words.title, facts: ["\(ChorePhrase.chores(doneCount)) done"])
        case .dayOver:
            return ActivityWords(words.title)
        }
    }
}

extension TodayActivityState.Chore {
    /// How to begin, when the person wrote that down. Otherwise where it is and how long it takes.
    var facts: [String] {
        firstStep.map { ["Start with: \($0)"] } ?? [room.title, ChorePhrase.duration(minutes: minutes)]
    }

    var spokenFacts: String {
        let length = ChorePhrase.spokenDuration(minutes: minutes)
        return firstStep.map { "\(length), start with: \($0)" } ?? "\(room.title), \(length)"
    }
}

extension FocusTimerActivityState {
    func words(for face: Face) -> ActivityWords {
        switch face {
        case .running:
            ActivityWords(choreTitle, facts: nextStep.map { ["Next: \($0)"] } ?? [])
        case .paused:
            ActivityWords(choreTitle, facts: ["Paused"])
        case .timeIsUp:
            ActivityWords("Time's up", facts: [choreTitle])
        case .done(let minutes):
            ActivityWords("Done", facts: ["\(FocusTimerFormat.minutes(minutes)) on \(choreTitle)"])
        }
    }
}
