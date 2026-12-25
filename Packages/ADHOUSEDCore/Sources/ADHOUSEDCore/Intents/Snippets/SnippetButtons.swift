#if os(iOS)
import SwiftUI

/// The two things to do from a snippet. Next to each other when there's room, so that they stay in sight.
struct SnippetButtons<Main: View, Other: View>: View {
    /// Not `.primary` where neither of them is what most people want next.
    var mainKind = ActionButtonStyle.Kind.primary
    @ViewBuilder let main: Main
    @ViewBuilder let other: Other

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                mainButton
                other.buttonStyle(.ad(.secondary))
            }
            VStack(spacing: 8) {
                mainButton
                other.buttonStyle(.ad(.secondary, expands: true))
            }
        }
    }

    private var mainButton: some View {
        main.buttonStyle(.ad(mainKind, expands: true))
    }
}
#endif
