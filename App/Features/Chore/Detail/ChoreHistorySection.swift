import ADHOUSEDCore
import SwiftData
import SwiftUI

/// How it has gone so far: the rhythm it really has, and every time it was done.
struct ChoreHistorySection: View {
    let chore: ChoreTask
    let home: HouseholdSnapshot
    @State private var history: ChoreHistory?
    @State private var entriesShown = 5
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    var body: some View {
        SettingsSection("History") {
            if let history {
                VStack(spacing: 10) {
                    if let suggestion = home.cadenceSuggestions[chore.id] {
                        CadenceNotice(chore: chore, suggestion: suggestion, home: home)
                    }
                    if history.entries.isEmpty {
                        NoHistoryYet()
                    } else {
                        ChoreRhythmCard(history: history, isShared: home.isShared)
                        entries(of: history)
                    }
                }
            }
        }
        // Reads every completion of the home, so only when something has changed.
        .onChange(of: home.now, initial: true) {
            history = ChoreHistory(of: chore.id, in: home.completions, now: home.now)
        }
    }

    private func entries(of history: ChoreHistory) -> some View {
        SettingsCard {
            ForEach(history.entries.prefix(entriesShown)) { entry in
                ChoreHistoryRow(
                    entry: entry,
                    name: home.isShared ? home.member(entry.memberID)?.displayName : nil,
                    now: home.now,
                    isLatest: entry.id == history.entries.first?.id
                ) {
                    takeBack(entry)
                }
            }
            if history.entries.count > entriesShown {
                SettingsButtonRow("Show earlier ones", systemImage: "clock.arrow.circlepath") {
                    withAnimation(.snappy) { entriesShown += 20 }
                }
            }
        }
    }

    private func takeBack(_ entry: ChoreHistory.Entry) {
        guard let record = home.completions.first(where: { $0.id == entry.id }) else { return }
        HapticsEngine.shared.playUndoRewind()
        withAnimation(.snappy) { session.takeBack(record, in: modelContext) }
    }
}

private struct NoHistoryYet: View {
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        Text("Nothing yet. Every time it's done shows up here.")
            .themeFont(.body, in: theme)
            .foregroundStyle(theme.secondaryInk)
            .frame(maxWidth: .infinity, alignment: .leading)
            .adCard()
    }
}

/// Offers a schedule that fits how the chore really goes.
private struct CadenceNotice: View {
    let chore: ChoreTask
    let suggestion: AdaptiveCadenceSuggestion
    let home: HouseholdSnapshot
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    var body: some View {
        let interval = ChoreInterval(count: suggestion.suggestedIntervalDays, unit: .days).simplified
        NoticeCard(systemImage: "calendar.badge.clock", title: "A better rhythm?", message: suggestion.promptText) {
            FlowChipLayout(horizontalSpacing: 8, verticalSpacing: 0) {
                Button("Change to \(interval.title.midSentence)") { use(interval) }
                    .buttonStyle(.ad(.secondary, size: .small))
                Button("Keep it as it is", action: keep)
                    .buttonStyle(.ad(.quiet, size: .small))
            }
        }
    }

    private func use(_ interval: ChoreInterval) {
        session.adjust(
            chore,
            of: home,
            message: "\(chore.title) comes up \(interval.title.midSentence)",
            in: modelContext
        ) {
            $0.schedule.interval = interval
        }
    }

    /// Asks again in a month, if it still looks that way.
    private func keep() {
        session.changeHome(in: modelContext) {
            chore.cadenceSuggestionDismissedUntil = Date.now.addingTimeInterval(30 * 86_400)
            chore.noteEdit()
        }
    }
}
