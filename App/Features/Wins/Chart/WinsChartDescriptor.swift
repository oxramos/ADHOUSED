import Accessibility
import ADHOUSEDCore
import SwiftUI

/// The chart as VoiceOver explores and plays it: one series of bars for each person.
struct WinsChartDescriptor: AXChartDescriptorRepresentable {
    let span: WinsSpan
    let bars: [WinsBar]
    let people: [ChartPeople.Person]

    func makeChartDescriptor() -> AXChartDescriptor {
        AXChartDescriptor(title: span.chartTitle, xAxis: periods, yAxis: wins, series: series)
    }

    func updateChartDescriptor(_ descriptor: AXChartDescriptor) {
        descriptor.title = span.chartTitle
        descriptor.xAxis = periods
        descriptor.yAxis = wins
        descriptor.series = series
    }

    private var periods: AXCategoricalDataAxisDescriptor {
        AXCategoricalDataAxisDescriptor(title: span == .week ? "Day" : "Week", categoryOrder: bars.map(\.name))
    }

    private var wins: AXNumericDataAxisDescriptor {
        let peak = Double(max(1, bars.map(\.total).max() ?? 0))
        return AXNumericDataAxisDescriptor(title: "Wins", range: 0...peak, gridlinePositions: []) {
            ChorePhrase.wins(Int($0))
        }
    }

    private var series: [AXDataSeriesDescriptor] {
        guard !people.isEmpty else {
            return [series(named: "Wins") { $0.total }]
        }
        return people.map { person in
            series(named: person.name) { bar in
                bar.parts.first { $0.memberID == person.id }?.count ?? 0
            }
        }
    }

    private func series(named name: String, count: (WinsBar) -> Int) -> AXDataSeriesDescriptor {
        AXDataSeriesDescriptor(
            name: name,
            isContinuous: false,
            dataPoints: bars.map { AXDataPoint(x: $0.name, y: Double(count($0))) }
        )
    }
}
