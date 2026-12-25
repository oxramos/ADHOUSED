import ADHOUSEDCore
import SwiftData
import SwiftUI

/// The break that's on, quick ways to start one, and the ones coming up.
///
/// It appears in its own sheet and as a page in Settings, so whatever shows it adds the title and `.undoToast()`.
struct BreaksContent: View {
    let home: HouseholdSnapshot

    @Environment(AppSession.self) private var session
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext
    @Environment(\.adhousedTheme) private var theme

    /// For the next break. A break that's on has a switch of its own.
    @State private var choresWait = true
    @State private var draft: BreakDraft?

    private static let choices: [VacationBreakPreset] = [
        .quickThreeHours, .restOfToday, .countrysideWeekend, .longWeekend, .weekVacation, .custom
    ]

    var body: some View {
        let now = Date.now
        let active = preferences.activeVacationBreak(at: now)
        let upcoming = preferences.activeOrUpcomingVacationBreaks(at: now).filter { $0.isUpcoming(at: now) }

        List {
            if let active {
                activeCard(active, now: now).themedListRow(top: 12)
            } else {
                pausedNotice(now: now)
                introduction.themedListRow(top: 12, bottom: 12)
                choiceCards(now: now).themedListRow()
                ChoresWaitToggle(isOn: $choresWait).adCard().themedListRow()
            }

            if !upcoming.isEmpty {
                SectionHeading("Coming up").themedListRow(top: 21, bottom: 3)
                ForEach(upcoming) { upcomingRow($0, now: now) }
            }

            if let active {
                Button("Plan another break") { planAnother(after: active) }
                    .buttonStyle(.ad(.quiet, expands: true))
                    .themedListRow(top: 12)
            }
        }
        .themedList()
        .animation(.snappy, value: preferences.vacationBreaks)
        .sheet(item: $draft) { draft in
            BreakEditor(draft) { changed in
                session.saveBreak(changed, in: modelContext)
            } onRemove: {
                session.removeBreak(draft.window, in: modelContext)
            }
        }
    }

    // MARK: - Rows

    private func activeCard(_ active: VacationBreakWindow, now: Date) -> some View {
        let waits = Binding {
            active.freezeChoreDecay
        } set: { isOn in
            var changed = active
            changed.freezeChoreDecay = isOn
            session.saveBreak(changed, in: modelContext)
        }
        return ActiveBreakCard(window: active, now: now, choresWait: waits) {
            session.endBreak(home: home, in: modelContext)
        } onEdit: {
            draft = BreakDraft(window: active, isNew: false)
        }
    }

    /// "Pause everything" in a notification quiets reminders for a while without starting a break.
    @ViewBuilder
    private func pausedNotice(now: Date) -> some View {
        if let until = home.household?.awayPauseUntil, until > now {
            NoticeCard(
                systemImage: "bell.slash.fill",
                title: "Reminders are paused",
                message: "They start again \(ChorePhrase.moment(until, now: now))."
            ) {
                Button("Turn them back on") { session.resumeReminders(pausedUntil: until, in: modelContext) }
                    .buttonStyle(.ad(.secondary, size: .small))
            }
            .themedListRow(top: 12)
        }
    }

    private var introduction: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Going away, or just need a breather?")
                .themeFont(.title, in: theme)
                .foregroundStyle(theme.primaryInk)
            // Breaks travel with a shared home, so they quiet everyone's reminders.
            Text(preferences.sharesHome
                ? "Reminders stay quiet for everyone in this home until it's over."
                : "Reminders stay quiet until you're back.")
                .themeFont(.body, in: theme)
                .foregroundStyle(theme.secondaryInk)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func choiceCards(now: Date) -> some View {
        CardGrid(Self.choices) { choice in
            let window = makeWindow(for: choice, from: now)
            BreakChoiceCard(
                title: choice.title,
                iconSymbol: choice.iconSymbol,
                dates: choice == .custom ? "Choose when it starts and ends" : BreakPhrase.range(of: window, now: now)
            ) {
                choose(choice)
            }
        }
    }

    private func upcomingRow(_ window: VacationBreakWindow, now: Date) -> some View {
        BreakRow(window: window, now: now) { edit(window) }
            .swipeActions {
                Button("Remove", systemImage: "trash", role: .destructive) {
                    session.removeBreak(window, in: modelContext)
                }
                Button("Change", systemImage: "pencil") { edit(window) }
                    .tint(theme.accentPrimary)
            }
            .themedListRow()
    }

    // MARK: - Actions

    private func choose(_ choice: VacationBreakPreset) {
        // Worked out again at the tap, because the cards may have been on screen for a while.
        let window = makeWindow(for: choice, from: .now)
        if choice == .custom {
            draft = BreakDraft(window: window, isNew: true)
        } else {
            session.saveBreak(window, in: modelContext)
        }
    }

    private func planAnother(after active: VacationBreakWindow) {
        let dayAfter = Calendar.current.date(byAdding: .day, value: 1, to: active.endDate) ?? active.endDate
        draft = BreakDraft(window: makeWindow(for: .custom, from: dayAfter), isNew: true)
    }

    private func edit(_ window: VacationBreakWindow) {
        draft = BreakDraft(window: window, isNew: false)
    }

    private func makeWindow(for choice: VacationBreakPreset, from start: Date) -> VacationBreakWindow {
        let range = choice.suggestedRange(
            from: start,
            awakeStartMinutes: home.household?.awakeStartMinutes ?? 8 * 60 + 30
        )
        return VacationBreakWindow(
            title: choice.defaultTitle,
            iconSymbol: choice.iconSymbol,
            startDate: range.start,
            endDate: range.end,
            freezeChoreDecay: choresWait
        )
    }
}
