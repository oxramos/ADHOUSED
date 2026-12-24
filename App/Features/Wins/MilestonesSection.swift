import ADHOUSEDCore
import SwiftUI

/// Quiet facts about everything done so far. None of them can shrink because of a slow week.
struct MilestonesSection: View {
    private let facts: [Fact]

    init(milestones: HomeMilestones, recap: WeeklyWinsRecap, home: HouseholdSnapshot) {
        facts = [
            Fact(totalOf: milestones, thisWeek: recap.totalWinsThisWeek, now: home.now),
            Fact(mostDoneIn: milestones, home: home),
            Fact(freshestRoom: recap.freshestRoom, home: home),
            Fact(longestStretchIn: milestones)
        ].compactMap { $0 }
    }

    var body: some View {
        if !facts.isEmpty {
            SectionHeading("Milestones")
                .themedListRow(top: 21, bottom: 3)
            VStack(alignment: .leading, spacing: 16) {
                ForEach(facts) { FactRow(fact: $0) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .adCard()
            .themedListRow()
        }
    }
}

private struct Fact: Identifiable {
    let systemImage: String
    let title: String
    let details: String

    var id: String { systemImage }
}

private extension Fact {
    /// "312 wins", once there is more to count than this week.
    init?(totalOf milestones: HomeMilestones, thisWeek: Int, now: Date) {
        guard let firstWinAt = milestones.firstWinAt, milestones.totalWins > thisWeek else { return nil }
        systemImage = "trophy.fill"
        title = ChorePhrase.wins(milestones.totalWins)
        details = "Since \(ChoreDay.name(firstWinAt, now: now))"
    }

    init?(mostDoneIn milestones: HomeMilestones, home: HouseholdSnapshot) {
        guard let mostDone = milestones.mostDoneChore,
              let chore = home.everyChore.first(where: { $0.id == mostDone.choreID }) else { return nil }
        systemImage = "repeat"
        title = chore.title
        details = "Done most often, \(mostDone.count) times"
    }

    /// Only while it really is fresh, and only when there are other rooms.
    init?(freshestRoom room: RoomCategory?, home: HouseholdSnapshot) {
        guard let room, home.rooms.count > 1, home.room(room)?.stage == .fresh else { return nil }
        systemImage = "leaf.fill"
        title = room.title
        details = "The freshest room right now"
    }

    init?(longestStretchIn milestones: HomeMilestones) {
        guard let stretch = milestones.longestFreshStretch else { return nil }
        systemImage = "calendar"
        title = "\(stretch.room.title), \(stretch.days) days"
        details = "The longest a room stayed fresh"
    }
}

private struct FactRow: View {
    let fact: Fact
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        RowOrColumn(alignment: .firstTextBaseline, spacing: 12, columnSpacing: 4) {
            Image(systemName: fact.systemImage)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(theme.accentInk)
                .frame(width: 26)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(fact.title)
                    .themeFont(.bodyStrong, in: theme)
                    .foregroundStyle(theme.primaryInk)
                Text(fact.details)
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.secondaryInk)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
