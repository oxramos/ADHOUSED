import ADHOUSEDCore
import SwiftData
import SwiftUI

/// After a few days away, or when a lot has piled up: a way to make today small again.
struct FreshStartNotice: View {
    let ready: Int
    let isBack: Bool
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    var body: some View {
        NoticeCard(
            systemImage: isBack ? "hand.wave.fill" : "wind",
            title: isBack ? "Welcome back" : "A lot is ready at once",
            message: """
            \(ChorePhrase.chores(ready)) are ready. Keep \(TodayNotice.freshStartKeeps) for today and move the rest to \
            the next few days?
            """
        ) {
            NoticeActions {
                Button("Fresh start") { session.startFresh(in: modelContext) }
                    .buttonStyle(.ad(.secondary, size: .small))
                Button("Keep them all") {
                    HapticsEngine.shared.playMechanicalTap()
                    session.hideFreshStart()
                }
                .buttonStyle(.ad(.quiet, size: .small))
            }
        }
    }
}
