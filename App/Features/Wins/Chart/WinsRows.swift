import ADHOUSEDCore
import SwiftUI

/// The chart at large text sizes: a line for every day or week with wins, latest first.
struct WinsRows: View {
    let bars: [WinsBar]
    let people: ChartPeople
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        let peak = bars.map(\.total).max() ?? 0
        VStack(alignment: .leading, spacing: 16) {
            ForEach(bars.reversed().filter { $0.total > 0 }) { bar in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(bar.name)
                        Spacer(minLength: 0)
                        Text("\(bar.total)").monospacedDigit()
                    }
                    .themeFont(bar.period.includesToday ? .bodyStrong : .body, in: theme)
                    .foregroundStyle(theme.primaryInk)
                    StackedLine(parts: bar.parts, peak: peak, people: people)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(bar.name)
                .accessibilityValue(spoken(bar))
            }
        }
    }

    /// "4 wins, Alex 3, Sam 1".
    private func spoken(_ bar: WinsBar) -> String {
        let shares = bar.parts.compactMap { part in
            people.person(part.memberID).map { "\($0.name) \(part.count)" }
        }
        return ([ChorePhrase.wins(bar.total)] + shares).joined(separator: ", ")
    }
}

/// A bar lying on its side.
private struct StackedLine: View {
    let parts: [WinsBar.Part]
    /// How many wins fill the whole width.
    let peak: Int
    let people: ChartPeople

    var body: some View {
        GeometryReader { proxy in
            let widthPerWin = proxy.size.width / CGFloat(max(1, peak))
            HStack(spacing: 2) {
                ForEach(parts) { part in
                    RoundedRectangle(cornerRadius: 3)
                        .fill(people.color(for: part.memberID))
                        .frame(width: max(4, widthPerWin * CGFloat(part.count) - 2))
                }
            }
        }
        .frame(height: 14)
    }
}
