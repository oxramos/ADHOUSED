import Foundation

/// How many chores fit below what's up next, and how tall their rows get.
struct WidgetRowFit: Equatable {
    let dueCount: Int
    /// Chores that can wait only show up once everything due has its place.
    let moreCount: Int
    let rowHeight: CGFloat

    /// - Parameters:
    ///   - rowHeights: What a row needs at least, and what it grows to when there is room to spare.
    ///   - headingHeight: What the heading above the chores that can wait takes up.
    init(height: CGFloat, rowHeights: ClosedRange<CGFloat>, headingHeight: CGFloat, dueCount: Int, moreCount: Int) {
        /// The half point makes up for heights that don't divide evenly.
        func rows(in height: CGFloat) -> Int { max(0, Int((height + 0.5) / rowHeights.lowerBound)) }

        let due = min(dueCount, rows(in: height))
        let left = height - CGFloat(due) * rowHeights.lowerBound - headingHeight
        let more = due == dueCount ? min(moreCount, rows(in: left)) : 0
        let available = height - (more > 0 ? headingHeight : 0)

        self.dueCount = due
        self.moreCount = more
        rowHeight = min(rowHeights.upperBound, max(rowHeights.lowerBound, available / CGFloat(max(1, due + more))))
    }
}
