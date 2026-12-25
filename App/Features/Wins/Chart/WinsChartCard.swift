import ADHOUSEDCore
import SwiftUI

/// Wins by day for this week, or by week for the last four.
struct WinsChartCard: View {
    let recent: RecentWins
    let home: HouseholdSnapshot
    @State private var span: WinsSpan
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(recent: RecentWins, home: HouseholdSnapshot) {
        self.recent = recent
        self.home = home
        // After a quiet week, the month has more to show.
        _span = State(initialValue: recent.recap.totalWinsThisWeek > 0 ? .week : .month)
    }

    var body: some View {
        let people = ChartPeople(in: home, weeks: recent.weeks, theme: theme)
        let bars = WinsBar.bars(for: span == .week ? recent.days : recent.weeks, span: span)
        VStack(alignment: .leading, spacing: 18) {
            Picker("Show wins of the last", selection: $span.animation(.easeInOut(duration: 0.25))) {
                Text("Week").tag(WinsSpan.week)
                Text("Month").tag(WinsSpan.month)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            VStack(alignment: .leading, spacing: 10) {
                chart(bars, people)
                    .id(span)
                    .transition(.opacity)
                if !people.everyone.isEmpty {
                    ChartLegend(people: people.everyone)
                }
            }
        }
        .adCard()
    }

    @ViewBuilder
    private func chart(_ bars: [WinsBar], _ people: ChartPeople) -> some View {
        let isEmpty = bars.allSatisfy { $0.total == 0 }
        if dynamicTypeSize < .xxLarge {
            WinsChart(span: span, bars: bars, people: people)
                .overlay { if isEmpty { nothingYet } }
        } else if isEmpty {
            nothingYet
        } else {
            WinsRows(bars: bars, people: people)
        }
    }

    private var nothingYet: some View {
        Text("Nothing here yet")
            .themeFont(.body, in: theme)
            .foregroundStyle(theme.secondaryInk)
    }
}

/// The color of each person in the chart.
private struct ChartLegend: View {
    let people: [ChartPeople.Person]
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        FlowChipLayout(horizontalSpacing: 16, verticalSpacing: 6) {
            ForEach(people) { person in
                HStack(spacing: 7) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(person.color)
                        .frame(width: 12, height: 12)
                    Text(person.title)
                        .themeFont(.caption, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                }
            }
        }
        // VoiceOver hears the names together with the numbers.
        .accessibilityHidden(true)
    }
}
