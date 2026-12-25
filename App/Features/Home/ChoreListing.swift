import ADHOUSEDCore
import Foundation

/// The list of all chores: what it shows and in which order.
struct ChoreListing {
    enum Order: String, CaseIterable, Identifiable {
        case due, room, name, recentlyDone

        var id: Self { self }

        var title: String {
            switch self {
            case .due: "When it's due"
            case .room: "Room"
            case .name: "Name"
            case .recentlyDone: "Most recently done"
            }
        }
    }

    /// Whose chores to show in a shared home.
    enum Person: Hashable {
        case everyone
        case member(UUID)
        /// Chores nobody in particular has to do.
        case anyone
    }

    struct Section: Identifiable {
        let title: String?
        let items: [ChoreItem]

        var id: String { title ?? "" }
    }

    var order = Order.due
    var person = Person.everyone
    var searchText = ""

    /// What is searched for, without the spaces around it.
    var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// `items` come most pressing first, and keep that order inside each section.
    func sections(of items: [ChoreItem], now: Date, calendar: Calendar = .current) -> [Section] {
        let shown = items.filter { matchesPerson($0, now: now) && matchesQuery($0) }
        let sections = switch order {
        case .due: byDueDate(shown, now: now, calendar: calendar)
        case .room: byRoom(shown)
        case .name: [Section(title: nil, items: shown.sorted(by: Self.comesFirst))]
        case .recentlyDone: byLastDone(shown, now: now, calendar: calendar)
        }
        return sections.filter { !$0.items.isEmpty }
    }

    // MARK: What to show

    private func matchesPerson(_ item: ChoreItem, now: Date) -> Bool {
        switch person {
        case .everyone: true
        case .member(let id): item.chore.responsibleMemberID(at: now) == id
        case .anyone: item.chore.responsibleMemberID(at: now) == nil
        }
    }

    private func matchesQuery(_ item: ChoreItem) -> Bool {
        query.isEmpty
            || item.chore.title.localizedStandardContains(query)
            || item.chore.room.title.localizedStandardContains(query)
    }

    // MARK: Order

    private func byDueDate(_ items: [ChoreItem], now: Date, calendar: Calendar) -> [Section] {
        let today = calendar.startOfDay(for: now)
        // Six days ahead, so a weekday name in this section can only mean one day.
        let endOfThisWeek = calendar.date(byAdding: .day, value: 7, to: today) ?? now
        let waiting = items.filter { !$0.belongsWithDue }
        let scheduled = waiting.filter { !$0.freshness.isOpenFlexiblePickup }
            .sorted { $0.freshness.dueDate < $1.freshness.dueDate }
        return [
            Section(title: "Due now", items: items.filter(\.belongsWithDue)),
            Section(title: "This week", items: scheduled.filter { $0.freshness.dueDate < endOfThisWeek }),
            Section(title: "Later", items: scheduled.filter { $0.freshness.dueDate >= endOfThisWeek }),
            Section(title: "Whenever you can", items: waiting.filter(\.freshness.isOpenFlexiblePickup))
        ]
    }

    private func byRoom(_ items: [ChoreItem]) -> [Section] {
        RoomCategory.allCases.map { room in
            Section(title: room.title, items: items.filter { $0.chore.room == room })
        }
    }

    private func byLastDone(_ items: [ChoreItem], now: Date, calendar: Calendar) -> [Section] {
        let today = calendar.startOfDay(for: now)
        let weekAgo = calendar.date(byAdding: .day, value: -6, to: today) ?? today
        let done = items
            .compactMap { item in item.chore.lastCompletedAt.map { (item: item, date: $0) } }
            .sorted { $0.date > $1.date }
        return [
            Section(title: "Done today", items: done.filter { $0.date >= today }.map(\.item)),
            Section(
                title: "Done in the last 7 days",
                items: done.filter { $0.date < today && $0.date >= weekAgo }.map(\.item)
            ),
            Section(title: "Done before that", items: done.filter { $0.date < weekAgo }.map(\.item)),
            Section(title: "Not done yet", items: items.filter { $0.chore.lastCompletedAt == nil })
        ]
    }

    private static func comesFirst(_ lhs: ChoreItem, _ rhs: ChoreItem) -> Bool {
        lhs.chore.title.localizedStandardCompare(rhs.chore.title) == .orderedAscending
    }
}

extension ChoreItem {
    /// A chore that is just showing its check mark keeps its place among the due ones until it moves on.
    var belongsWithDue: Bool { freshness.isActionableToday || isSettling }
}
