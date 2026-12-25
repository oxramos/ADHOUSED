import ADHOUSEDCore
import SwiftUI

/// Lays its content out at full size and shows it smaller, so a picture of a screen keeps the real proportions.
///
/// It's only something to look at: it can't be tapped, VoiceOver skips it, and its text doesn't follow Dynamic Type.
/// Whatever shows it says in words what it is.
struct Miniature<Content: View>: View {
    let scale: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        MiniatureLayout(scale: scale) {
            content
                .dynamicTypeSize(.large)
                .scaleEffect(scale, anchor: .topLeading)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// `scaleEffect` changes how big something looks but not how much room it takes. This changes the room.
private struct MiniatureLayout: Layout {
    let scale: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let full = subviews.first?.sizeThatFits(fullSize(proposal)) ?? .zero
        return CGSize(width: full.width * scale, height: full.height * scale)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: fullSize(ProposedViewSize(bounds.size)))
    }

    private func fullSize(_ proposal: ProposedViewSize) -> ProposedViewSize {
        ProposedViewSize(width: proposal.width.map { $0 / scale }, height: proposal.height.map { $0 / scale })
    }
}

extension View {
    /// Shows the view in a theme other than the one in use.
    func sampleTheme(_ theme: ADHOUSEDThemeTokens) -> some View {
        environment(\.adhousedTheme, theme)
            .environment(\.colorScheme, theme.isDark ? .dark : .light)
            .fontDesign(theme.fontDesign)
    }
}
