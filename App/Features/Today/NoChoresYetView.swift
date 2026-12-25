import ADHOUSEDCore
import SwiftUI

/// Today before there are any chores: two ways to add the first ones.
struct NoChoresYetView: View {
    @Environment(AppSession.self) private var session

    var body: some View {
        ScrollView {
            EmptyStateView(
                systemImage: "checklist",
                title: "No chores yet",
                message: "Start with a few from the catalog, or type in the one that's on your mind."
            ) {
                VStack(spacing: 6) {
                    Button("Pick from the catalog", systemImage: "square.grid.2x2") { session.present(.catalog) }
                        .buttonStyle(.ad(.primary, size: .large))
                    Button("Type one in") { session.present(.quickAdd(text: nil)) }
                        .buttonStyle(.ad(.quiet))
                }
            }
            .padding(.top, 60)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background { ThemedCanvas() }
        .navigationTitle("Today")
        .navigationBarTitleDisplayMode(.inline)
    }
}
