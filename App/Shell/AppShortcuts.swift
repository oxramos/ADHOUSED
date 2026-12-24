import ADHOUSEDCore
import AppIntents
import SwiftData

/// What people can say to Siri or find in Spotlight and the Shortcuts app without setting anything up.
///
/// Call `updateAppShortcutParameters()` when chores change, because Siri only listens for the names it was given.
struct AppShortcuts: AppShortcutsProvider {
    static let shortcutTileColor: ShortcutTileColor = .grayGreen

    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: WhatsNextIntent(),
            phrases: [
                "What's next in \(.applicationName)",
                "What should I do next in \(.applicationName)",
                "What's my next chore in \(.applicationName)",
                "What's due in \(.applicationName)",
                "Ask \(.applicationName) what's next"
            ],
            shortTitle: "What's next",
            systemImageName: "arrow.right.circle"
        )
        AppShortcut(
            intent: StartChoreTimerIntent(),
            phrases: [
                "Start a chore timer in \(.applicationName)",
                "Start a timer in \(.applicationName)",
                "Get me started in \(.applicationName)",
                "Start a timer for \(\.$chore) in \(.applicationName)",
                "Start a timer for the \(\.$chore) in \(.applicationName)"
            ],
            shortTitle: "Start a timer",
            systemImageName: "timer"
        )
        AppShortcut(
            intent: MarkChoreDoneIntent(),
            phrases: [
                "Mark a chore done in \(.applicationName)",
                "I finished a chore in \(.applicationName)",
                "Mark \(\.$chore) done in \(.applicationName)",
                "Mark the \(\.$chore) done in \(.applicationName)",
                "Check off \(\.$chore) in \(.applicationName)"
            ],
            shortTitle: "Mark a chore done",
            systemImageName: "checkmark.circle"
        )
        AppShortcut(
            intent: AddChoreIntent(),
            phrases: [
                "Add a chore in \(.applicationName)",
                "Add a chore to \(.applicationName)",
                "Add a new chore to \(.applicationName)",
                "Remember a chore in \(.applicationName)"
            ],
            shortTitle: "Add a chore",
            systemImageName: "plus.circle"
        )
        AppShortcut(
            intent: OpenScreenIntent(.helpMeChoose),
            phrases: [
                "Help me choose a chore in \(.applicationName)",
                "Pick a chore for me in \(.applicationName)",
                "Help me decide in \(.applicationName)"
            ],
            shortTitle: "Help me choose",
            systemImageName: "wand.and.stars"
        )
        AppShortcut(
            intent: PauseChoreRemindersIntent(),
            phrases: [
                "Pause my chore reminders in \(.applicationName)",
                "Pause \(.applicationName) reminders",
                "Pause \(.applicationName) reminders for \(\.$length)",
                "Pause \(.applicationName) for \(\.$length)"
            ],
            shortTitle: "Pause reminders",
            systemImageName: "bell.slash"
        )
        AppShortcut(
            intent: ResumeChoreRemindersIntent(),
            phrases: [
                "Resume my chore reminders in \(.applicationName)",
                "Resume \(.applicationName) reminders",
                "Turn \(.applicationName) reminders back on"
            ],
            shortTitle: "Resume reminders",
            systemImageName: "bell"
        )
        AppShortcut(
            intent: OpenChoreIntent(),
            phrases: [
                "Open a chore in \(.applicationName)",
                "Open \(\.$target) in \(.applicationName)",
                "Show me the \(\.$target) in \(.applicationName)"
            ],
            shortTitle: "Open a chore",
            systemImageName: "magnifyingglass"
        )
    }
}

/// "Add a chore." Siri asks which one, and quick add makes sense of the answer. "Water the plants every Saturday, 10
/// minutes" says it all.
struct AddChoreIntent: ChoreActionIntentProtocol, UndoableIntent {
    static let title: LocalizedStringResource = "Add a chore"
    static let description = IntentDescription(
        "Adds a chore from a sentence, such as “Water the plants every Saturday, 10 minutes”.",
        resultValueName: "New chore"
    )

    static var parameterSummary: some ParameterSummary {
        Summary("Add \(\.$sentence) to your chores")
    }

    @Parameter(
        title: "Chore",
        description: "What to do. How often, how long, where and who does it can be part of the sentence.",
        requestValueDialog: "What's the chore?"
    )
    var sentence: String

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<ChoreEntity> & ProvidesDialog & ShowsSnippetIntent {
        let context = try IntentHome.open()
        var (home, entry) = try understand(in: context)
        if entry.isEmpty { throw $sentence.needsValueError("What's the chore?") }
        if let namesake = entry.namesakeID.flatMap(home.item(for:)) {
            try await requestConfirmation(
                actionName: .add,
                dialog: "You already have \(namesake.chore.title). Add another one?"
            )
            // The home can change while someone thinks about the answer.
            (home, entry) = try understand(in: context)
        }

        let chore = try IntentHome.change { try ChoreBuilder.add(entry.draft, to: home, in: context) }
        let added = AddedChore(chore, from: entry)
        let entity = ChoreEntity(chore)
        let answer = spokenAnswer(about: chore, from: entry.draft, in: home)
        undoManager?.registerUndo(withTarget: SharedStore.shared) { store in
            // If this can't be saved, the chore stays, and it can be deleted in the app.
            try? AddedChore.undo([added], in: store.container.mainContext)
        }
        undoManager?.setActionName("Add chore")
        await IntentHome.finishFollowUp()

        return .result(
            value: entity,
            dialog: IntentDialog(full: "\(answer)", supporting: "Added to your chores."),
            snippetIntent: AddedChoreSnippetIntent(taskIDString: entity.id, name: added.title)
        )
    }

    /// Reads the sentence the way quick add does, which knows the names of the people and chores in the home.
    @MainActor
    private func understand(in context: ModelContext) throws -> (home: HouseholdSnapshot, entry: QuickAddEntry) {
        let home = HouseholdSnapshot.build(
            from: .init(
                households: try context.fetch(FetchDescriptor<Household>(sortBy: [SortDescriptor(\.createdAt)])),
                members: try context.fetch(FetchDescriptor<HouseholdMember>(sortBy: [SortDescriptor(\.sortOrder)])),
                tasks: try context.fetch(FetchDescriptor<ChoreTask>()),
                completions: [],
                deferrals: []
            ),
            preferences: .shared
        )
        return (home, QuickAddEntry(sentence, in: home))
    }

    /// "Added Vacuum for Sam. Due tomorrow, then every Tuesday. 15 minutes, bedroom." There may be no screen to check
    /// on, so this repeats everything that was understood.
    @MainActor
    private func spokenAnswer(about chore: ChoreTask, from draft: QuickAddDraft, in home: HouseholdSnapshot) -> String {
        let person = draft.memberName.map { $0 == home.activeMember?.displayName ? " for you" : " for \($0)" }
        return ["Added \(chore.title)\(person ?? "")", chore.spokenRhythm, draft.spokenDetails]
            .filter { !$0.isEmpty }
            .map { $0 + "." }
            .joined(separator: " ")
    }
}

private extension ChoreTask {
    /// "Due tomorrow, then every Tuesday and Friday". Days are written out, because "every Tue" isn't something to say.
    var spokenRhythm: String {
        let schedule = ChorePhrase.schedule(for: self)
        if isFlexibleWhenAble { return schedule }

        let due = ChorePhrase.due(for: self, freshness: FreshnessCalculator.snapshot(for: self))
        guard scheduleMode == .fixedCalendar, fixedRuleKind == .weeklyDays, (1..<7).contains(fixedWeekdays.count) else {
            return "\(due), then \(schedule.midSentence)"
        }
        let days = fixedWeekdays.map { Calendar.current.weekdaySymbols[$0 - 1] }
        return "\(due), then every \(days.formatted(.list(type: .and)))"
    }
}

private extension QuickAddDraft {
    /// "15 minutes, bedroom, alarm at 8:00 PM". Leaves out what quick add only guessed.
    var spokenDetails: String {
        [
            stated.contains(.duration) ? ChorePhrase.spokenDuration(minutes: estimatedMinutes) : nil,
            stated.contains(.room) ? room.title : nil,
            wantsTakeTurns ? "Taking turns" : nil,
            stated.contains(.reminder) ? spokenReminders : nil
        ]
        .compactMap { $0 }
        .enumerated()
        .map { $0.offset == 0 ? $0.element : $0.element.midSentence }
        .joined(separator: ", ")
    }

    private var spokenReminders: String {
        let isWholePhrase = !remindersEnabled || reminderStyle == .cutoffSystemAlarm
        return isWholePhrase ? summary(of: .reminder) : "\(reminderStyle.title) reminders"
    }
}
