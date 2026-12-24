import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Offers a schedule that fits how often a chore really gets done.
struct RhythmNotice: View {
    let suggestion: AdaptiveCadenceSuggestion
    let home: HouseholdSnapshot
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    var body: some View {
        if let chore = home.item(for: suggestion.taskID)?.chore {
            NoticeCard(systemImage: "calendar.badge.clock", title: chore.title, message: suggestion.promptText) {
                NoticeActions {
                    Button("Change") { change(chore) }
                        .buttonStyle(.ad(.secondary, size: .small))
                    Button("Keep as is") { session.keepAsItIs(chore, in: modelContext) }
                        .buttonStyle(.ad(.quiet, size: .small))
                }
            }
        }
    }

    private func change(_ chore: ChoreTask) {
        let interval = ChoreInterval(count: suggestion.suggestedIntervalDays, unit: .days).simplified
        let message = "\(chore.title) comes up \(interval.title.midSentence)"
        session.makeEasier(chore, of: home, message: message, in: modelContext) { $0.schedule.interval = interval }
    }
}
