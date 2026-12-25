import Foundation

/// Picks the times at which a widget changes what it shows.
enum WidgetSchedule {
    /// Changes that follow each other faster than this can be dropped by the system.
    private static let spacing: TimeInterval = 5 * 60

    /// - Parameters:
    ///   - exact: Times that have to be met to the second, like the end of "Undo".
    ///   - changes: Times at which something may look different. Several close together share one entry.
    static func dates(from now: Date, until end: Date, exact: [Date] = [], changes: [Date]) -> [Date] {
        var dates = [now] + Set(exact).filter { $0 > now && $0 < end }.sorted()
        var latest = dates.max() ?? now
        for change in changes.sorted() where change > latest && change < end {
            latest = max(change, latest.addingTimeInterval(spacing))
            dates.append(latest)
        }
        return dates
    }

    /// Full hours (or every few of them) between two times.
    static func hours(from start: Date, until end: Date, every step: Int = 1) -> [Date] {
        let interval = TimeInterval(step * 3600)
        let first = (start.timeIntervalSinceReferenceDate / interval).rounded(.up) * interval
        return stride(from: first, to: end.timeIntervalSinceReferenceDate, by: interval)
            .map(Date.init(timeIntervalSinceReferenceDate:))
    }
}
