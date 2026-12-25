import ADHOUSEDCore
import SwiftUI

/// One time the chore was done, with a way to take it back.
struct ChoreHistoryRow: View {
    let entry: ChoreHistory.Entry
    /// Who did it, in homes with more than one person.
    let name: String?
    let now: Date
    let isLatest: Bool
    let takeBack: () -> Void
    @Environment(\.adhousedTheme) private var theme

    private var day: String { ChoreDay.name(entry.date, now: now) }

    var body: some View {
        RowOrColumn(spacing: 12, columnSpacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: entry.isPartial ? "circle.lefthalf.filled" : "checkmark.circle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(theme.freshInk)
                    .accessibilityHidden(true)
                facts
            }
            takeBackControl
        }
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        .frame(minHeight: 52)
    }

    private var facts: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(day)
                .themeFont(.body, in: theme)
                .foregroundStyle(theme.primaryInk)
            MetaLine([
                entry.isPartial ? "Did some" : nil,
                entry.date.formatted(date: .omitted, time: .shortened),
                name,
                entry.timedMinutes.map { "Took \(FocusTimerFormat.minutes($0))" }
            ])
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var takeBackControl: some View {
        if isLatest {
            Button("Undo", action: takeBack)
                .buttonStyle(.ad(.quiet, size: .small))
                .accessibilityLabel("Undo \(day)")
        } else {
            // One tap further away, because nobody takes back something from last week without looking for it.
            MoreMenu("Options for \(day)") {
                Button("This didn't happen", systemImage: "arrow.uturn.backward", action: takeBack)
            }
        }
    }
}
