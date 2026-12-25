import ADHOUSEDCore
import Charts
import SwiftUI

/// Bars stacked by person. Every bar carries its number, so there is no scale to read.
struct WinsChart: View {
    let span: WinsSpan
    let bars: [WinsBar]
    let people: ChartPeople
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiatesWithoutColor

    private static let plotHeight: CGFloat = 150

    var body: some View {
        Chart {
            RuleMark(y: .value("Wins", 0.0))
                .foregroundStyle(theme.hairline)
            ForEach(bars) { bar in
                if bar.period.includesToday { highlight(bar) }
                ForEach(bar.parts) { part in
                    mark(part, of: bar)
                }
            }
        }
        .chartXScale(domain: bars.map(\.label))
        .chartYScale(domain: 0...top)
        .chartXAxis { labels }
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .chartPlotStyle { $0.frame(height: Self.plotHeight) }
        // Larger text gets rows instead of bars.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(span.chartTitle)
        .accessibilityValue(spokenBars)
        .accessibilityChartDescriptor(WinsChartDescriptor(span: span, bars: bars, people: people.everyone))
    }

    /// Leaves room for the number on the tallest bar. One win in a week stays a small bar, not a towering one.
    private var top: Double {
        Double(max(4, bars.map(\.total).max() ?? 0)) * 1.18
    }

    /// "Friday, 2 wins. Today, 1 win".
    private var spokenBars: String {
        bars.filter { $0.total > 0 }
            .map { "\($0.name), \(ChorePhrase.wins($0.total))" }
            .joined(separator: ". ")
    }

    // MARK: Marks

    private func mark(_ part: WinsBar.Part, of bar: WinsBar) -> some ChartContent {
        BarMark(
            x: .value("Day", bar.label),
            yStart: .value("Wins", Double(part.start)),
            yEnd: .value("Wins", Double(part.end)),
            width: .fixed(24)
        )
        .foregroundStyle(people.color(for: part.memberID))
        .clipShape(BarPartShape(isTop: part.isTop))
        .annotation(position: .top, spacing: 4) {
            if part.isTop { total(of: bar) }
        }
        .annotation(position: .overlay) {
            if differentiatesWithoutColor, let emoji = people.person(part.memberID)?.emoji, hasRoomForEmoji(part) {
                Text(emoji).font(.system(size: 13))
            }
        }
    }

    private func total(of bar: WinsBar) -> some View {
        Text("\(bar.total)")
            .themeFont(.captionStrong, in: theme)
            .monospacedDigit()
            .foregroundStyle(bar.period.includesToday ? theme.primaryInk : theme.secondaryInk)
    }

    private func hasRoomForEmoji(_ part: WinsBar.Part) -> Bool {
        Self.plotHeight * CGFloat(part.count) / CGFloat(top) >= 18
    }

    /// A soft band behind the bar that is still growing.
    private func highlight(_ bar: WinsBar) -> some ChartContent {
        BarMark(
            x: .value("Day", bar.label),
            yStart: .value("Wins", 0.0),
            yEnd: .value("Wins", top),
            width: .ratio(0.9)
        )
        .foregroundStyle(theme.primaryInk.opacity(0.06))
        .cornerRadius(8)
    }

    // MARK: Labels

    private var labels: some AxisContent {
        AxisMarks(values: bars.map(\.label)) { value in
            AxisValueLabel(collisionResolution: .disabled, verticalSpacing: 6) {
                if let label = value.as(String.self) {
                    axisLabel(label, isToday: label == bars.last?.label)
                }
            }
        }
    }

    private func axisLabel(_ label: String, isToday: Bool) -> some View {
        Text(label)
            .themeFont(isToday ? .captionStrong : .caption, in: theme)
            .foregroundStyle(isToday ? theme.primaryInk : theme.secondaryInk)
            .multilineTextAlignment(.center)
            // The card stays as tall when switching between days and weeks.
            .lineLimit(2, reservesSpace: true)
    }
}

/// A part of a bar: round at the very top, or else two points short of the next part so they read as separate.
private struct BarPartShape: Shape {
    let isTop: Bool

    func path(in rect: CGRect) -> Path {
        if isTop {
            return UnevenRoundedRectangle(topLeadingRadius: 5, topTrailingRadius: 5).path(in: rect)
        }
        let gap = min(2, rect.height / 3)
        return Path(CGRect(x: rect.minX, y: rect.minY + gap, width: rect.width, height: rect.height - gap))
    }
}
