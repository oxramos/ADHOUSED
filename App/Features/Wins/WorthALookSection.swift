import ADHOUSEDCore
import SwiftData
import SwiftUI

/// What the history suggests to change about a chore: how often it comes up, or how long it takes.
struct WorthALookSection: View {
    let home: HouseholdSnapshot

    /// More than a few at a time would be a chore of its own.
    private static let limit = 3

    var body: some View {
        let insights = home.chores.lazy.compactMap { ChoreInsight(for: $0.chore, in: home) }
        let suggestions = Array(insights.prefix(Self.limit))
        if !suggestions.isEmpty {
            SectionHeading("Worth a look")
                .themedListRow(top: 21, bottom: 3)
            ForEach(suggestions) { suggestion in
                ChoreInsightCard(insight: suggestion, home: home)
                    .themedListRow()
            }
        }
    }
}

/// One thing the history says about a chore.
private struct ChoreInsight: Identifiable {
    enum Change {
        case interval(ChoreInterval)
        case minutes(Int)
    }

    let chore: ChoreTask
    let change: Change
    let message: String

    var id: UUID { chore.id }

    /// The rhythm comes first, because it changes more. The length can wait for another time.
    init?(for chore: ChoreTask, in home: HouseholdSnapshot) {
        self.chore = chore
        if let cadence = home.cadenceSuggestions[chore.id] {
            change = .interval(ChoreInterval(count: cadence.suggestedIntervalDays, unit: .days).simplified)
            message = cadence.promptText
        } else if let length = home.learnedDurations[chore.id], !chore.restsFromSuggestions(at: home.now) {
            change = .minutes(length.suggestedMinutes)
            let current = FocusTimerFormat.minutes(length.currentEstimatedMinutes)
            message = "\(length.summaryBadge). Change it from \(current)?"
        } else {
            return nil
        }
    }

    var systemImage: String {
        switch change {
        case .interval: "calendar.badge.clock"
        case .minutes: "hourglass"
        }
    }

    /// "Change to every 10 days".
    var acceptTitle: String {
        switch change {
        case .interval(let interval): "Change to \(interval.title.midSentence)"
        case .minutes(let minutes): "Change to \(FocusTimerFormat.minutes(minutes))"
        }
    }
}

private struct ChoreInsightCard: View {
    let insight: ChoreInsight
    let home: HouseholdSnapshot
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    var body: some View {
        NoticeCard(systemImage: insight.systemImage, title: insight.chore.title, message: insight.message) {
            FlowChipLayout(horizontalSpacing: 8, verticalSpacing: 0) {
                Button(insight.acceptTitle, action: accept)
                    .buttonStyle(.ad(.secondary, size: .small))
                Button("Keep it as it is") { session.keepAsItIs(insight.chore, in: modelContext) }
                    .buttonStyle(.ad(.quiet, size: .small))
            }
        }
    }

    private func accept() {
        let chore = insight.chore
        switch insight.change {
        case .interval(let interval):
            let message = "\(chore.title) comes up \(interval.title.midSentence)"
            session.makeEasier(chore, of: home, message: message, in: modelContext) { $0.schedule.interval = interval }
        case .minutes(let minutes):
            let message = "\(chore.title) is set to \(FocusTimerFormat.minutes(minutes))"
            session.adjust(chore, of: home, message: message, in: modelContext) { $0.setMinutes(minutes) }
        }
    }
}
