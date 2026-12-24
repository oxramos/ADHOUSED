#if os(iOS)
import SwiftUI

/// The system cuts Live Activities off at 160 points. This offers its content that much and no more, so that a
/// `ViewThatFits` inside finds the version that fits, and takes up only the height the content needs.
struct LiveActivityHeightLimit: Layout {
    private static let tallest: CGFloat = 160
    /// The system draws the content in the height it asked for, but rounded to whole pixels. Without some leeway, the
    /// version that just fitted wouldn't anymore, and a smaller one would leave empty strips at the edges.
    private static let rounding: CGFloat = 1

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.first?.sizeThatFits(limited(proposal)) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: limited(proposal))
    }

    private func limited(_ proposal: ProposedViewSize) -> ProposedViewSize {
        ProposedViewSize(width: proposal.width, height: min((proposal.height ?? Self.tallest) + Self.rounding, Self.tallest))
    }
}
#endif
