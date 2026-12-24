import Foundation
import SwiftData

/// The home as the widgets see it: read from the shared database once, then asked how it looks at different times.
@MainActor
final class WidgetHome {
    private let records: HomeRecords
    /// What was done lately, without what `rewind(to:)` took back.
    private var completions: [CompletionRecord]
    private let daytime: WidgetDaytime
    private let preferences = ADHOUSEDPreferences.shared
    /// Chores that were checked off moments ago and can still be undone.
    private var justDone: Set<UUID> = []

    /// The rows a widget can hold at most. Anything beyond that only costs memory in every timeline entry.
    private static let longestList = 16

    /// Throws when the database can't be opened, for example before the first unlock after a restart.
    init(now: Date) throws {
        records = try HomeRecords(in: IntentHome.reader())
        let since = min(Calendar.current.startOfDay(for: now), now.addingTimeInterval(-60))
        completions = try records.context.fetch(
            FetchDescriptor<CompletionRecord>(predicate: #Predicate { $0.completedAt >= since })
        )
        daytime = WidgetDaytime(
            startMinutes: records.household?.awakeStartMinutes ?? Household.usualDayStart,
            endMinutes: records.household?.awakeEndMinutes ?? Household.usualDayEnd
        )
    }

    // MARK: When things change

    /// The seconds at which "Undo" goes away.
    var undoEnds: [Date] {
        records.chores.compactMap { $0.pendingUndoCompletionID == nil ? nil : $0.pendingUndoExpiresAt }
    }

    /// New days, new parts of the day, and the ends of breaks and pauses.
    func changes(from start: Date, until end: Date) -> [Date] {
        daytime.changes(from: start, until: end)
            + preferences.vacationBreaks.flatMap { [$0.startDate, $0.endDate] }
            + records.chores.compactMap(\.pausedUntil)
            + [records.household?.awayPauseUntil].compactMap { $0 }
    }

    /// Puts chores that can still be undone at `date` back to how they were before they were checked off, so they keep
    /// their place until then. None of that is ever saved. Has to be called with the latest date first.
    func rewind(to date: Date) {
        for chore in records.chores where chore.hasActiveUndoGraceWindow(at: date) {
            guard let position = completions.firstIndex(where: { $0.id == chore.pendingUndoCompletionID }),
                  (try? CompletionHistory.undo(completions[position], of: chore, in: records.context)) != nil else {
                continue
            }
            completions.remove(at: position)
            chore.pendingUndoCompletionID = nil
            justDone.insert(chore.id)
        }
    }

    // MARK: Chores

    func chores(showing selection: WidgetSelection, at date: Date) -> WidgetChoresContent {
        WidgetChoresContent(records.afterBreaks(at: date) { state(showing: selection, at: date) })
    }

    private func state(showing selection: WidgetSelection, at date: Date) -> WidgetChoresContent.State {
        if records.chores.isEmpty { return .message(.noChores) }
        if case .oneChore(let id) = selection.scope {
            let chore = records.chores.first { $0.id == id }
            return chore.map { .oneChore(value(for: $0, at: date)) } ?? .message(.chooseChore)
        }
        if let window = preferences.activeVacationBreak(at: date) { return .message(.onBreak(window, now: date)) }
        return list(showing: selection, at: date)
    }

    private func list(showing selection: WidgetSelection, at date: Date) -> WidgetChoresContent.State {
        if case .room(let room) = selection.scope, !records.chores.contains(where: { $0.room == room }) {
            return .message(.emptyRoom(room))
        }
        let picks = ChoresForToday(in: records, onlyMine: selection.onlyMine, now: date, including: selection.includes)
        let comingUp = moreChores(.comingUp, picks.comingUp, at: date)
        let more = moreChores(.whenAble, picks.whenAble, at: date) ?? comingUp
        let isWholeDay = selection.scope == .dueToday
        let doneBefore = completions(matching: selection, on: date).count

        if picks.due.isEmpty {
            // With everything due out of the way the day is done. Chores without a date only get the stage on days
            // that had nothing else.
            guard doneBefore == 0, !picks.whenAble.isEmpty else {
                return .message(.nothingDue(
                    in: isWholeDay ? nil : selection.heading,
                    afterFinishing: doneBefore,
                    next: picks.comingUp.first.map { value($0, at: date) },
                    more: more
                ))
            }
            let heading = isWholeDay ? WidgetMoreChores.Kind.whenAble.heading : selection.heading
            return .chores(list(heading, picks.whenAble, progress: nil, more: comingUp, at: date))
        }

        let justDoneCount = picks.due.filter { justDone.contains($0.task.id) }.count
        let progress = Double(doneBefore + justDoneCount) / Double(doneBefore + picks.due.count)
        return .chores(list(selection.heading, picks.due, progress: progress, more: more, at: date))
    }

    private func list(
        _ heading: String,
        _ items: [ChoresForToday.Item],
        progress: Double?,
        more: WidgetMoreChores?,
        at date: Date
    ) -> WidgetChoreList {
        let left = items.filter { !justDone.contains($0.task.id) }
        return WidgetChoreList(
            heading: heading,
            chores: items.prefix(Self.longestList).map { value($0, at: date) },
            leftCount: left.count,
            leftMinutes: left.reduce(0) { $0 + max(1, $1.task.estimatedMinutes) },
            progress: progress,
            more: more,
            remindersReturn: records.remindersReturn(at: date).map { ChorePhrase.moment($0, now: date) }
        )
    }

    private func moreChores(
        _ kind: WidgetMoreChores.Kind,
        _ items: [ChoresForToday.Item],
        at date: Date
    ) -> WidgetMoreChores? {
        guard !items.isEmpty else { return nil }
        return WidgetMoreChores(kind: kind, chores: items.prefix(Self.longestList).map { value($0, at: date) })
    }

    private func completions(matching selection: WidgetSelection, on date: Date) -> [CompletionRecord] {
        completions.filter { record in
            guard Calendar.current.isDate(record.completedAt, inSameDayAs: date) else { return false }
            // The day's total also counts chores that were put away after they were done.
            return selection.scope == .dueToday
                || records.chores.contains { $0.id == record.taskID && selection.includes($0) }
        }
    }

    private func value(_ item: ChoresForToday.Item, at date: Date) -> WidgetChore {
        WidgetChore(
            item.task,
            snapshot: item.snapshot,
            progress: justDone.contains(item.task.id) ? .justDone : .open,
            in: records,
            now: date
        )
    }

    private func value(for chore: ChoreTask, at date: Date) -> WidgetChore {
        let wasDoneToday = chore.lastCompletedAt.map { Calendar.current.isDate($0, inSameDayAs: date) } ?? false
        return WidgetChore(
            chore,
            snapshot: FreshnessCalculator.snapshot(for: chore, now: date),
            progress: justDone.contains(chore.id) ? .justDone : (wasDoneToday ? .doneToday : .open),
            in: records,
            now: date
        )
    }

    // MARK: Rooms

    func rooms(at date: Date) -> WidgetHomeContent {
        if records.chores.isEmpty { return WidgetHomeContent(.message(.noChores)) }
        if let window = preferences.activeVacationBreak(at: date) {
            return WidgetHomeContent(.message(.onBreak(window, now: date)))
        }

        let items = records.afterBreaks(at: date) {
            records.chores.map { (room: $0.room, snapshot: FreshnessCalculator.snapshot(for: $0, now: date)) }
        }
        let rooms = RoomCategory.allCases.compactMap { room -> WidgetRoom? in
            let inRoom = items.filter { $0.room == room }.map(\.snapshot)
            guard !inRoom.isEmpty else { return nil }
            return WidgetRoom(
                room: room,
                freshness: Self.average(inRoom),
                dueCount: inRoom.filter(\.isActionableToday).count
            )
        }
        return WidgetHomeContent(.rooms(rooms, freshness: Self.average(items.map(\.snapshot))))
    }

    private static func average(_ snapshots: [TaskFreshnessSnapshot]) -> Double {
        (snapshots.reduce(0) { $0 + $1.batteryFill } / Double(max(1, snapshots.count))).roundedForWidget
    }

    // MARK: Relevance

    /// More useful the more there is to do, and most of all in the evening. Not at all at night or when nothing is due.
    func relevance(of content: WidgetChoresContent, at date: Date) -> Double {
        let leftCount = switch content.state {
        case .chores(let list) where list.isDueToday: list.leftCount
        case .oneChore(let chore) where chore.isDue: 1
        default: 0
        }
        guard leftCount > 0 else { return 0 }
        let usefulness = Double(10 + min(5, leftCount))
        return switch daytime.part(of: date) {
        case .night: 0
        case .day: usefulness
        case .evening: usefulness * 2
        }
    }

    func relevance(of content: WidgetHomeContent, at date: Date) -> Double {
        guard case .rooms(let rooms, _) = content.state, daytime.part(of: date) != .night else { return 0 }
        return rooms.contains { $0.dueCount > 0 } ? 5 : 0
    }
}
