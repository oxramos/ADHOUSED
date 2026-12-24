import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Laying out line by line")
struct FlowLinesTests {
    private func lines(_ widths: [CGFloat], within limit: CGFloat, height: CGFloat = 20) -> FlowLines {
        FlowLines(
            sizes: widths.map { CGSize(width: $0, height: height) },
            within: limit,
            spacing: CGSize(width: 10, height: 5)
        )
    }

    @Test("What fits on one line takes only the room it needs")
    func oneLine() {
        let row = lines([50, 30, 20], within: 400)
        #expect(row.size == CGSize(width: 120, height: 20))
        #expect(row.origins(in: 120, indent: 0) == [CGPoint(x: 0, y: 0), CGPoint(x: 60, y: 0), CGPoint(x: 100, y: 0)])
    }

    @Test("The next line starts when something doesn't fit anymore")
    func wrapping() {
        let rows = lines([50, 40, 30, 60], within: 100)
        #expect(rows.size == CGSize(width: 100, height: 45))
        #expect(rows.origins(in: 100, indent: 0) == [
            CGPoint(x: 0, y: 0), CGPoint(x: 60, y: 0), CGPoint(x: 0, y: 25), CGPoint(x: 40, y: 25)
        ])
    }

    @Test("Asked again with exactly the room it said it needs, it keeps its lines")
    func madeToMeasure() {
        for widths in [[50, 40, 30, 60], [33.3, 12.7, 90.1, 0.1, 47.9]] as [[CGFloat]] {
            let first = lines(widths, within: 130)
            #expect(lines(widths, within: first.size.width).size == first.size)
            // Rounded to whole pixels
            #expect(lines(widths, within: first.size.width - 0.3).size == first.size)
        }
    }

    @Test("Something wider than the room has a line of its own")
    func tooWide() {
        let rows = lines([20, 300, 20], within: 100)
        #expect(rows.size == CGSize(width: 300, height: 70))
    }

    @Test("Shorter lines can sit in the middle or at the end")
    func alignment() {
        let rows = lines([60, 30, 40], within: 100)
        #expect(rows.origins(in: 100, indent: 0.5).last == CGPoint(x: 30, y: 25))
        #expect(rows.origins(in: 100, indent: 1).last == CGPoint(x: 60, y: 25))
    }

    @Test("Lower things sit in the middle of their line")
    func heights() {
        let row = FlowLines(
            sizes: [CGSize(width: 10, height: 40), CGSize(width: 10, height: 20)],
            within: 100,
            spacing: .zero
        )
        #expect(row.size.height == 40)
        #expect(row.origins(in: 20, indent: 0) == [CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 10)])
    }

    @Test("Nothing needs no room")
    func empty() {
        let nothing = lines([], within: 100)
        #expect(nothing.size == .zero)
        #expect(nothing.origins(in: 100, indent: 0).isEmpty)
    }
}
