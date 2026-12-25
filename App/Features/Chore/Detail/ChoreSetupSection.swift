import ADHOUSEDCore
import SwiftData
import SwiftUI

/// How the chore is set up. Every row opens the editor where it can be changed.
struct ChoreSetupSection: View {
    let item: ChoreItem
    let home: HouseholdSnapshot
    let openEditor: (ChoreEditorSection) -> Void
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    private var chore: ChoreTask { item.chore }

    var body: some View {
        let draft = ChoreDraft(chore: chore, home: home)
        SettingsSection("Details") {
            SettingsCard {
                row("How often", value: ChorePhrase.schedule(for: chore), opens: .schedule)
                row("How long", value: ChorePhrase.spokenDuration(minutes: chore.estimatedMinutes), opens: .length)
                if let learned = home.learnedDurations[item.id] {
                    LearnedLengthRow(insight: learned) { use(learned) }
                }
                row("Reminders", value: draft.reminderSummary, opens: .reminders)
                if home.isShared {
                    row("Who does it", value: draft.ownerSummary(in: home), opens: .owner)
                }
                row("Room", value: chore.room.title, opens: .room)
            }
        }
    }

    private func row(_ title: String, value: String, opens section: ChoreEditorSection) -> some View {
        ChoreSetupRow(title: title, value: value) { openEditor(section) }
    }

    private func use(_ learned: LearnedDurationInsight) {
        session.adjust(
            chore,
            of: home,
            message: "\(chore.title) is set to \(FocusTimerFormat.minutes(learned.suggestedMinutes))",
            in: modelContext
        ) {
            $0.setMinutes(learned.suggestedMinutes)
        }
    }
}

private struct ChoreSetupRow: View {
    let title: String
    let value: String
    let action: () -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        Button(action: action) {
            SettingsRowLayout(title, value: value) {
                Image(systemName: "chevron.forward")
                    .imageScale(.small)
                    .foregroundStyle(theme.secondaryInk)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(.pressableRow)
        .accessibilityHint("Opens the editor")
    }
}

/// What the timer has learned, next to what the chore is set to.
private struct LearnedLengthRow: View {
    let insight: LearnedDurationInsight
    let use: () -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                text
                Spacer(minLength: 0)
                button
            }
            VStack(alignment: .leading, spacing: 4) {
                text.fixedSize(horizontal: false, vertical: true)
                button
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private var text: some View {
        Text(insight.summaryBadge)
            .themeFont(.body, in: theme)
            .foregroundStyle(theme.secondaryInk)
    }

    private var button: some View {
        Button("Use that", action: use)
            .buttonStyle(.ad(.secondary, size: .small))
            .accessibilityLabel("Set it to \(FocusTimerFormat.minutes(insight.suggestedMinutes))")
    }
}
