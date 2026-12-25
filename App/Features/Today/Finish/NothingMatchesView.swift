import ADHOUSEDCore
import SwiftUI

/// A filter is on and leaves nothing due. Taking it off is one tap away, so nobody thinks the day is done.
struct NothingMatchesView: View {
    let onShowEverything: () -> Void

    var body: some View {
        EmptyStateView(
            systemImage: "line.3.horizontal.decrease.circle",
            title: "Nothing here right now",
            message: "None of today's chores fit this filter."
        ) {
            Button("Take the filter off", action: onShowEverything)
                .buttonStyle(.ad(.secondary))
        }
    }
}
