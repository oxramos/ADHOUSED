import Foundation

/// Where things go when they're laid out next to each other, with a new line whenever the next one doesn't fit.
struct FlowLines: Equatable {
    private struct Line: Equatable {
        var items: Range<Int>
        var width: CGFloat
        var height: CGFloat
    }

    let sizes: [CGSize]
    private let spacing: CGSize
    private let lines: [Line]

    init(sizes: [CGSize], within limit: CGFloat, spacing: CGSize) {
        var lines: [Line] = []
        for (index, size) in sizes.enumerated() {
            // A space made to measure may come back rounded, which mustn't start a new line.
            if let line = lines.last, line.width + spacing.width + size.width <= limit + 0.5 {
                lines[lines.count - 1] = Line(
                    items: line.items.lowerBound..<index + 1,
                    width: line.width + spacing.width + size.width,
                    height: max(line.height, size.height)
                )
            } else {
                lines.append(Line(items: index..<index + 1, width: size.width, height: size.height))
            }
        }
        self.sizes = sizes
        self.spacing = spacing
        self.lines = lines
    }

    /// As wide as the longest line, and no wider.
    var size: CGSize {
        CGSize(
            width: lines.map(\.width).max() ?? 0,
            height: lines.reduce(0) { $0 + $1.height } + spacing.height * CGFloat(max(0, lines.count - 1))
        )
    }

    /// The top leading corner of everything, in a space that's `width` wide.
    /// - Parameter indent: How much of the room that a line leaves goes in front of it, from 0 to 1.
    func origins(in width: CGFloat, indent: CGFloat) -> [CGPoint] {
        var origins: [CGPoint] = []
        var y: CGFloat = 0
        for line in lines {
            var x = (width - line.width) * indent
            for size in sizes[line.items] {
                origins.append(CGPoint(x: x, y: y + (line.height - size.height) / 2))
                x += size.width + spacing.width
            }
            y += line.height + spacing.height
        }
        return origins
    }
}
