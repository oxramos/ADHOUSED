import ADHOUSEDCore
import Foundation

extension WinsSpan {
    var chartTitle: String { self == .week ? "Wins by day" : "Wins by week" }
}

/// One bar of the wins chart, and what to call it.
struct WinsBar: Identifiable {
    /// One person's wins, stacked on top of the ones before.
    struct Part: Identifiable {
        let memberID: UUID?
        let start: Int
        let end: Int
        let isTop: Bool

        var id: UUID? { memberID }
        var count: Int { end - start }
    }

    let period: WinsPeriod
    /// "Tuesday", "Today" or "2 weeks ago".
    let name: String
    /// The same for the narrow space under a bar: "Tue", "Today" or "2 weeks" and "ago" on two lines.
    let label: String
    let parts: [Part]

    var id: Date { period.id }
    var total: Int { period.total }

    /// - Parameter periods: Oldest first, up to today.
    static func bars(for periods: [WinsPeriod], span: WinsSpan) -> [WinsBar] {
        periods.enumerated().map { index, period in
            WinsBar(period, span: span, barsAgo: periods.count - 1 - index)
        }
    }

    private init(_ period: WinsPeriod, span: WinsSpan, barsAgo: Int) {
        self.period = period
        switch (span, barsAgo) {
        case (.week, 0):
            name = "Today"
            label = name
        case (.week, _):
            name = period.start.formatted(.dateTime.weekday(.wide))
            label = period.start.formatted(.dateTime.weekday(.abbreviated))
        case (.month, 0):
            name = "This week"
            label = "This\nweek"
        case (.month, 1):
            name = "Last week"
            label = "Last\nweek"
        case (.month, _):
            name = "\(barsAgo) weeks ago"
            label = "\(barsAgo) weeks\nago"
        }

        var parts: [Part] = []
        for share in period.shares {
            let start = parts.last?.end ?? 0
            parts.append(Part(
                memberID: share.memberID,
                start: start,
                end: start + share.count,
                isTop: parts.count == period.shares.count - 1
            ))
        }
        self.parts = parts
    }
}
