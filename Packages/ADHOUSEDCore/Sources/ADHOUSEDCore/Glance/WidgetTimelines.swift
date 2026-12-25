import Foundation

/// Works out what the widgets show from now until they read the home again.
@MainActor
public enum WidgetTimelines {
    /// The plan reaches further than the next refresh, because the system takes its time with those.
    private static let reach: TimeInterval = 36 * 3600
    private static let refreshInterval: TimeInterval = 12 * 3600
    private static let retryInterval: TimeInterval = 15 * 60

    public static func chores(showing selection: WidgetSelection, now: Date = .now) -> WidgetPlan<WidgetChoresContent> {
        guard let home = try? WidgetHome(now: now) else {
            return retryLater(WidgetChoresContent(.message(.unavailable)), now: now)
        }
        let end = now.addingTimeInterval(reach)
        let dates = WidgetSchedule.dates(
            from: now,
            until: end,
            exact: home.undoEnds,
            changes: looks(from: now, until: end) + home.changes(from: now, until: end)
        )
        return plan(for: dates) { date in
            home.rewind(to: date)
            let content = home.chores(showing: selection, at: date)
            return (content, home.relevance(of: content, at: date))
        }
    }

    public static func rooms(now: Date = .now) -> WidgetPlan<WidgetHomeContent> {
        guard let home = try? WidgetHome(now: now) else {
            return retryLater(WidgetHomeContent(.message(.unavailable)), now: now)
        }
        let end = now.addingTimeInterval(reach)
        let dates = WidgetSchedule.dates(
            from: now,
            until: end,
            changes: looks(from: now, until: end) + home.changes(from: now, until: end)
        )
        return plan(for: dates) { date in
            let content = home.rooms(at: date)
            return (content, home.relevance(of: content, at: date))
        }
    }

    /// A chore can become due at any time of the day, so every hour gets a look. Every three hours is enough past the
    /// next refresh, where the plan only matters if that comes late.
    private static func looks(from now: Date, until end: Date) -> [Date] {
        let refresh = now.addingTimeInterval(refreshInterval)
        return WidgetSchedule.hours(from: now, until: refresh)
            + WidgetSchedule.hours(from: refresh, until: end, every: 3)
    }

    /// Builds the moments from the last to the first, and leaves out those that look like the one before.
    private static func plan<Content>(
        for dates: [Date],
        looking look: (Date) -> (content: Content, relevance: Double)
    ) -> WidgetPlan<Content> {
        var moments: [WidgetPlan<Content>.Moment] = []
        for date in dates.reversed() {
            let view = look(date)
            if let later = moments.last, later.content == view.content, later.relevance == view.relevance {
                moments.removeLast()
            }
            moments.append(.init(date: date, content: view.content, relevance: view.relevance))
        }
        return WidgetPlan(
            moments: moments.reversed(),
            refreshAt: dates[0].addingTimeInterval(refreshInterval),
            look: .current
        )
    }

    private static func retryLater<Content>(_ content: Content, now: Date) -> WidgetPlan<Content> {
        WidgetPlan(
            moments: [.init(date: now, content: content, relevance: 0)],
            refreshAt: now.addingTimeInterval(retryInterval),
            look: .current
        )
    }
}
