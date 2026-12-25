import ADHOUSEDCore
import Foundation

/// The last four weeks in numbers, worked out once for the whole screen.
struct RecentWins {
    let recap: WeeklyWinsRecap
    let days: [WinsPeriod]
    let weeks: [WinsPeriod]
    /// What each person did in the last seven days.
    let highlights: [MemberHighlights]

    var hasWins: Bool { weeks.contains { $0.total > 0 } }

    init(in home: HouseholdSnapshot) {
        // Four weeks and a day, so a clock change can't cut off the first one.
        let start = home.now.addingTimeInterval(-29 * 86_400)
        let wins = Array(home.wins.prefix { $0.completedAt >= start })
        // In a home with one person there's nobody to tell apart.
        let people = home.isShared ? home.members.map(\.id) : []
        recap = InsightsEngine.weeklyWins(tasks: home.everyChore, completions: wins, now: home.now)
        days = InsightsEngine.winsByPeriod(.week, completions: wins, memberIDs: people, now: home.now)
        weeks = InsightsEngine.winsByPeriod(.month, completions: wins, memberIDs: people, now: home.now)
        highlights = InsightsEngine.weeklyHighlights(memberIDs: people, completions: wins, now: home.now)
    }
}
