import ADHOUSEDCore
import Foundation

/// The line being typed in quick add: the words, what was understood, and what was picked by hand on top of that.
struct QuickAddEntry {
    private(set) var text = ""
    private(set) var draft = QuickAddDraft()
    /// Chores from the catalog that fit the words and that the home doesn't have yet.
    private(set) var suggestions: [StarterChoreTemplate] = []
    /// The chore in the home that already goes by this name.
    private(set) var namesakeID: UUID?
    private var picks = QuickAddDraft()
    private var pickedDetails: Set<QuickAddDraft.Detail> = []

    init() {}

    init(_ text: String, in home: HouseholdSnapshot) {
        type(text, in: home)
    }

    /// Whether there's nothing to add yet.
    var isEmpty: Bool { draft.title.isEmpty }

    /// Whether some of the words turned into details, so the chore will be called something else than what was typed.
    var isRenamed: Bool {
        draft.title.localizedCaseInsensitiveCompare(text.trimmingCharacters(in: .whitespacesAndNewlines)) != .orderedSame
    }

    mutating func type(_ newText: String, in home: HouseholdSnapshot) {
        text = newText
        draft = QuickAddParser.parse(
            newText,
            memberNames: home.namesToAssign,
            ownName: home.ownNameToAssign,
            templates: StarterCatalog.combinedTemplates
        )
        if isEmpty {
            // Starting over starts with a clean slate. What was picked belonged to the line before.
            pickedDetails = []
        }
        if draft.firstDue.isToday(home.now) { draft.firstDue = .today }
        draft.take(pickedDetails, from: picks)
        lookAround(in: home)
    }

    /// Changes a detail by hand. It stays that way while the person keeps typing.
    mutating func pick(_ detail: QuickAddDraft.Detail, _ change: (inout QuickAddDraft) -> Void) {
        change(&draft)
        picks.take([detail], from: draft)
        pickedDetails.insert(detail)
        draft.take([detail], from: picks)
    }

    /// Takes a chore from the catalog, and keeps the details that were already typed.
    mutating func use(_ template: StarterChoreTemplate, in home: HouseholdSnapshot) {
        let line = QuickAddParser.renaming(
            text,
            to: template.title,
            memberNames: home.namesToAssign,
            ownName: home.ownNameToAssign
        )
        type(line, in: home)
    }

    private mutating func lookAround(in home: HouseholdSnapshot) {
        let chores = home.chores.map(\.chore) + home.archivedChores
        suggestions = QuickAddParser.suggestions(
            for: text,
            in: StarterCatalog.combinedTemplates,
            excluding: chores.map(\.title)
        )
        let name = QuickAddParser.nameKey(draft.title)
        namesakeID = name.isEmpty ? nil : chores.first { QuickAddParser.nameKey($0.title) == name }?.id
    }
}

private extension HouseholdSnapshot {
    /// Someone who lives alone doesn't assign chores, so "for Sam" is then part of the name.
    var namesToAssign: [String] { isShared ? members.map(\.displayName) : [] }
    var ownNameToAssign: String? { isShared ? activeMember?.displayName : nil }
}

private extension QuickAddDraft.FirstDue {
    /// "On Saturday" typed on a Saturday means today, not a week from now.
    func isToday(_ now: Date, calendar: Calendar = .current) -> Bool {
        switch self {
        case .today: true
        case .weekday(let day): calendar.component(.weekday, from: now) == day
        case .thisWeekend: calendar.isDateInWeekend(now)
        case .tomorrow, .justDone: false
        }
    }
}
