import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Everything that was done, day by day, with a way to take back each entry.
struct WinHistorySection: View {
    let home: HouseholdSnapshot
    @State private var daysShown = Self.daysAtOnce

    /// Days with wins. The others are simply left out.
    private static let daysAtOnce = 14

    var body: some View {
        let history = InsightsEngine.history(of: home.wins, days: daysShown)
        let chores = Dictionary(home.everyChore.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        SectionHeading("History")
            .themedListRow(top: 21, bottom: 0)
        ForEach(history.days) { day in
            let isToday = Calendar.current.isDate(day.start, inSameDayAs: home.now)
            DayHeading(title: ChoreDay.name(day.start, now: home.now))
                .themedListRow(top: day.id == history.days.first?.id ? 8 : 16, bottom: 0)
            ForEach(day.records) { record in
                WinRow(record: record, chore: chores[record.taskID], isToday: isToday, home: home)
                    .themedListRow(top: 0, bottom: 0)
            }
        }
        if history.hasOlderDays {
            Button("Show more") {
                withAnimation(.snappy) { daysShown += Self.daysAtOnce }
            }
            .buttonStyle(.ad(.secondary, expands: true))
            .themedListRow(top: 16, bottom: 24)
        }
    }
}

private struct DayHeading: View {
    let title: String
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        Text(title)
            .themeFont(.captionStrong, in: theme)
            .foregroundStyle(theme.secondaryInk)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct WinRow: View {
    let record: CompletionRecord
    let chore: ChoreTask?
    let isToday: Bool
    let home: HouseholdSnapshot

    var body: some View {
        if isToday {
            // The same row as on Today, where a slip of the finger gets noticed.
            DoneRow(
                item: DoneItem(record: record, chore: chore, member: home.member(record.completedByMemberID)),
                home: home
            )
        } else {
            EarlierWinRow(record: record, chore: chore, home: home)
        }
    }
}

/// A win from another day. Taking it back is one tap further away, because that can't be undone.
private struct EarlierWinRow: View {
    let record: CompletionRecord
    let chore: ChoreTask?
    let home: HouseholdSnapshot
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    private var title: String { chore?.title ?? "A deleted chore" }

    var body: some View {
        HStack(spacing: 12) {
            RowOrColumn(spacing: 12, columnSpacing: 2) {
                Image(systemName: record.isPartial ? "circle.lefthalf.filled" : "checkmark.circle.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(theme.freshInk)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .themeFont(.body, in: theme)
                        .foregroundStyle(theme.primaryInk)
                    MetaLine([
                        record.isPartial ? "Did some" : nil,
                        record.completedAt.formatted(date: .omitted, time: .shortened),
                        home.isShared ? home.member(record.completedByMemberID)?.displayName : nil
                    ])
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            MoreMenu("Options for \(title)") {
                if let chore, !chore.isArchived {
                    Button("Show details", systemImage: "info.circle") { session.present(.choreDetail(chore)) }
                }
                Button("This didn't happen", systemImage: "arrow.uturn.backward", action: takeBack)
            }
        }
        .padding(.leading, 6)
    }

    private func takeBack() {
        HapticsEngine.shared.playUndoRewind()
        withAnimation(.snappy) { session.takeBack(record, in: modelContext) }
    }
}
