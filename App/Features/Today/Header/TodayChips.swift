import ADHOUSEDCore
import SwiftUI

/// What makes Today shorter right now: the energy from the check-in, and filters that go away with a tap.
struct TodayChips: View {
    let capacity: DailyCapacity?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppSession.self) private var session

    var body: some View {
        let filter = session.filter
        if capacity != nil || filter.isActive {
            ChipFlow {
                if let capacity {
                    ChipButton(capacity.shortTitle, systemImage: "sun.max.fill") { session.present(.checkIn) }
                        .accessibilityLabel(capacity.spokenTitle)
                        .accessibilityHint("Changes today's check-in")
                }
                if let room = filter.room {
                    chip(room.title) { $0.room = nil }
                }
                if filter.quickOnly {
                    chip(TodayFilterMenu.quickOnesTitle) { $0.quickOnly = false }
                }
                if filter.includesEveryone {
                    chip(TodayFilterMenu.everyoneTitle) { $0.includesEveryone = false }
                }
            }
            .themedListRow(top: 7)
        }
    }

    private func chip(_ title: String, remove: @escaping (inout ChoreFilter) -> Void) -> some View {
        ChipButton(title, systemImage: "xmark", isSelected: true) {
            HapticsEngine.shared.playMechanicalTap()
            withAnimation(reduceMotion ? nil : .snappy) { remove(&session.filter) }
        }
        .accessibilityLabel("Filter: \(title)")
        .accessibilityHint("Takes it off")
    }
}

private extension DailyCapacity {
    /// "Low energy · 20 min".
    var shortTitle: String {
        [energyTitle, minutesAvailable.map { ChorePhrase.duration(minutes: $0) }]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    var spokenTitle: String {
        [energyTitle, minutesAvailable.map { ChorePhrase.spokenDuration(minutes: $0) }]
            .compactMap { $0 }
            .joined(separator: ", ")
    }

    private var energyTitle: String { "\(energy.title) energy" }
}
