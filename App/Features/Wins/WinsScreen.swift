import ADHOUSEDCore
import SwiftUI

/// The Wins tab: what got done, who did what, and how it adds up over time. It doesn't rank anyone, and nothing on it
/// goes back to zero.
struct WinsScreen: View {
    let home: HouseholdSnapshot
    @State private var milestones: HomeMilestones?

    var body: some View {
        NavigationStack {
            List {
                if home.wins.isEmpty {
                    NoWinsYet(hasChores: !home.chores.isEmpty)
                        .themedListRow(top: 40)
                } else {
                    WinsOverview(home: home, milestones: milestones)
                }
            }
            .themedList()
            .animation(.snappy, value: home.completions.count)
            .revealsTitle("Wins")
            .toolbar { TabToolbar(home: home) }
        }
        // Reads everything that was ever done, so only while this tab is open and only when there's something new.
        .task(id: HistoryVersion(home)) {
            milestones = InsightsEngine.milestones(
                tasks: home.everyChore,
                completions: Array(home.wins),
                now: home.now
            )
        }
    }
}

private struct WinsOverview: View {
    let home: HouseholdSnapshot
    let milestones: HomeMilestones?

    var body: some View {
        let recent = RecentWins(in: home)
        ScreenHeader(recent.recap.headline, subtitle: recent.recap.subheadline)
            .themedListRow(top: 8, bottom: 8)
        if recent.hasWins {
            WinsChartCard(recent: recent, home: home)
                .themedListRow(top: 10)
        }
        if home.isShared {
            TogetherSection(highlights: recent.highlights, home: home)
        }
        WorthALookSection(home: home)
        if let milestones {
            MilestonesSection(milestones: milestones, recap: recent.recap, home: home)
        }
        WinHistorySection(home: home)
    }
}

/// Changes when the milestones may have changed.
private struct HistoryVersion: Equatable {
    private let winCount: Int
    private let latestWin: UUID?
    private let choreCount: Int
    private let today: Date

    init(_ home: HouseholdSnapshot) {
        winCount = home.completions.count
        latestWin = home.wins.first?.id
        choreCount = home.chores.count
        today = Calendar.current.startOfDay(for: home.now)
    }
}

private struct NoWinsYet: View {
    let hasChores: Bool
    @Environment(AppSession.self) private var session

    var body: some View {
        EmptyStateView(
            systemImage: "trophy",
            title: "Your first win will show up here",
            message: "Finish a chore, or just some of one. Both count."
        ) {
            if hasChores {
                Button("Help me choose") { session.present(.helpMeChoose) }
                    .buttonStyle(.ad(.primary))
            } else {
                Button("Add a chore") { session.present(.quickAdd(text: nil)) }
                    .buttonStyle(.ad(.primary))
            }
        }
    }
}
