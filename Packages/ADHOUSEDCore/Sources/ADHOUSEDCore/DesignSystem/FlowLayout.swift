import SwiftUI

/// Lays views out next to each other and starts a new line when the next one doesn't fit. Nothing gets cut off on narrow
/// screens or with large text, and the layout is only as wide as its longest line.
public struct FlowChipLayout: Layout {
    /// How shorter lines sit below longer ones: `.leading`, `.center` or `.trailing`.
    public var alignment: HorizontalAlignment
    public var horizontalSpacing: CGFloat
    public var verticalSpacing: CGFloat

    /// The lines SwiftUI asked for last. It asks for their size first and for the same lines again to place the views.
    public struct Cache {
        var width: CGFloat?
        var lines: FlowLines?
    }

    public init(
        alignment: HorizontalAlignment = .leading,
        horizontalSpacing: CGFloat = 6,
        verticalSpacing: CGFloat = 6
    ) {
        self.alignment = alignment
        self.horizontalSpacing = horizontalSpacing
        self.verticalSpacing = verticalSpacing
    }

    public func makeCache(subviews: Subviews) -> Cache { Cache() }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        lines(of: subviews, within: proposal.width, cache: &cache).size
    }

    public func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout Cache
    ) {
        // The bounds are as wide as the longest line, so the lines have to come from the width that was offered.
        let lines = lines(of: subviews, within: proposal.width, cache: &cache)
        let origins = lines.origins(in: bounds.width, indent: indent)
        for (index, subview) in subviews.enumerated() {
            subview.place(
                at: CGPoint(x: bounds.minX + origins[index].x, y: bounds.minY + origins[index].y),
                proposal: ProposedViewSize(lines.sizes[index])
            )
        }
    }

    private var indent: CGFloat {
        switch alignment {
        case .center: 0.5
        case .trailing: 1
        default: 0
        }
    }

    private func lines(of subviews: Subviews, within width: CGFloat?, cache: inout Cache) -> FlowLines {
        if let lines = cache.lines, cache.width == width { return lines }
        let limit = width ?? .infinity
        // With endless room, views that stretch would never end. They show the size they'd like to have instead.
        let offer = ProposedViewSize(width: limit.isFinite ? limit : nil, height: nil)
        let sizes = subviews.map { subview in
            let size = subview.sizeThatFits(offer)
            return CGSize(width: min(size.width, limit), height: size.height)
        }
        let spacing = CGSize(width: horizontalSpacing, height: verticalSpacing)
        let lines = FlowLines(sizes: sizes, within: limit, spacing: spacing)
        cache = Cache(width: width, lines: lines)
        return lines
    }
}
