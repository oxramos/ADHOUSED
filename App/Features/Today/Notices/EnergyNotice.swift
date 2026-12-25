import ADHOUSEDCore
import SwiftData
import SwiftUI

/// The morning's check-in in one tap.
struct EnergyNotice: View {
    let onClose: () -> Void
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    var body: some View {
        NoticeCard(
            systemImage: "sun.max.fill",
            title: "How's your energy today?",
            message: "Today's list will match it.",
            onDismiss: onClose
        ) {
            NoticeActions {
                ForEach(DailyCapacity.Energy.allCases) { energy in
                    Button(energy.title) {
                        session.planDay(for: DailyCapacity(energy: energy, minutesAvailable: nil), in: modelContext)
                    }
                    .buttonStyle(.ad(.secondary, size: .small))
                    .accessibilityLabel("\(energy.title) energy")
                }
                Button("More") { session.present(.checkIn) }
                    .buttonStyle(.ad(.quiet, size: .small))
                    .accessibilityLabel("Set energy and minutes")
            }
        }
    }
}
