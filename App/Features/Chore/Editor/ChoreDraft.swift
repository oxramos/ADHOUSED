import ADHOUSEDCore
import Foundation

/// Everything the editor can change about a chore. It stays apart from the chore until it's saved, so leaving the
/// editor without saving changes nothing.
struct ChoreDraft: Equatable {
    var title = ""
    var iconSymbol = "sparkles"
    var room = RoomCategory.general
    var schedule: Schedule
    private(set) var minutes = 5
    var effort = EnergyLevel.lowSpoons
    var reminders = Reminders()
    var owner: Owner
    var firstStep = ""
    var steps: [Step] = []
    var start = Start()

    init(schedule: Schedule, owner: Owner) {
        self.schedule = schedule
        self.owner = owner
    }

    var hasTitle: Bool { !title.trimmed.isEmpty }

    /// The draft as it would be saved: without stray spaces around names and steps, and without empty steps.
    var tidied: ChoreDraft {
        var draft = self
        draft.title = title.trimmed
        draft.firstStep = firstStep.trimmed
        draft.steps = steps.compactMap { step in
            let text = step.text.trimmed
            return text.isEmpty ? nil : Step(id: step.id, text: text)
        }
        return draft
    }

    /// Whether leaving now would lose something.
    func hasChanges(from original: ChoreDraft) -> Bool {
        tidied != original.tidied
    }

    /// Picks the icon and room that go with the name, except for what the person has chosen.
    mutating func followTitle(keepingIcon: Bool, keepingRoom: Bool) {
        var suggestion = QuickAddParser.parse(title)
        if keepingRoom { suggestion.take([.room], from: QuickAddDraft(room: room)) }
        room = suggestion.room
        if !keepingIcon { iconSymbol = suggestion.iconSymbol }
    }

    /// Effort goes along with the length until someone says otherwise.
    mutating func setMinutes(_ newValue: Int) {
        let effortWasGuessed = effort == QuickAddParser.energyLevel(forMinutes: minutes)
        minutes = min(max(1, newValue), Self.longest)
        if effortWasGuessed { effort = QuickAddParser.energyLevel(forMinutes: minutes) }
    }

    static let longest = 8 * 60
    /// The lengths offered as one-tap choices.
    static let usualMinutes = [2, 5, 10, 15, 20, 30, 45, 60]

    /// Goes up to the next minute for short chores and to the next five minutes for longer ones.
    mutating func lengthen() {
        setMinutes(minutes < 10 ? minutes + 1 : (minutes / 5 + 1) * 5)
    }

    mutating func shorten() {
        setMinutes(minutes <= 10 ? minutes - 1 : (minutes - 1) / 5 * 5)
    }
}

extension String {
    fileprivate var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
