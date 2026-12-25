import ADHOUSEDCore
import Foundation

/// The times a chore was done, and what they say about it.
///
/// Holds copies of the records: a record that was just taken back can't be read any more.
struct ChoreHistory {
    struct Entry: Identifiable, Equatable {
        let id: UUID
        let date: Date
        let memberID: UUID?
        /// How long a timer ran for it, if one did.
        let timedMinutes: Int?
        let isPartial: Bool
    }

    static let weeksShown = 8

    /// Newest first.
    let entries: [Entry]
    /// How many days usually pass between one time and the next, once there is enough to go by.
    let usualDays: Int?
    private let now: Date

    /// - Parameter completions: Newest first, of any chore.
    init(of choreID: UUID, in completions: [CompletionRecord], now: Date) {
        entries = completions.filter { $0.taskID == choreID }.map { record in
            Entry(
                id: record.id,
                date: record.completedAt,
                memberID: record.completedByMemberID,
                timedMinutes: record.sprintSecondsElapsed.flatMap { $0 >= 30 ? Int((Double($0) / 60).rounded()) : nil },
                isPartial: record.isPartial
            )
        }
        usualDays = Self.usualDays(between: entries.filter { !$0.isPartial }.map(\.date))
        self.now = now
    }

    /// The entries of the last eight weeks, each with its place on a line from then (0) to now (1).
    var recent: [(entry: Entry, position: Double)] {
        let span = TimeInterval(Self.weeksShown * 7 * 86_400)
        return entries.compactMap { entry in
            let position = 1 - now.timeIntervalSince(entry.date) / span
            return position >= 0 ? (entry, min(1, position)) : nil
        }
    }

    /// The middle value of the latest gaps, so one long pause doesn't change the answer.
    private static func usualDays(between newestFirst: [Date]) -> Int? {
        let gaps = zip(newestFirst, newestFirst.dropFirst())
            .map { $0.timeIntervalSince($1) / 86_400 }
            // Twice within half a day is one visit.
            .filter { $0 >= 0.5 }
            .prefix(9)
            .sorted()
        guard gaps.count >= 2 else { return nil }
        let middle = gaps.count / 2
        let median = gaps.count.isMultiple(of: 2) ? (gaps[middle - 1] + gaps[middle]) / 2 : gaps[middle]
        return max(1, Int(median.rounded()))
    }
}
