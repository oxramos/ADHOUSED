import SwiftUI

/// Rings only, as large as they get, for homes with more rooms than there is space for names.
struct WidgetRoomGrid: View {
    @Environment(\.adhousedTheme) private var theme
    let rooms: [WidgetRoom]
    let isWide: Bool

    private static let spacing: CGFloat = 8

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if hasSummary { summary }
            GeometryReader { space in
                let size = dialSize(in: space.size)
                VStack(spacing: Self.spacing) {
                    ForEach(rows, id: \.first?.id) { row in
                        HStack(spacing: Self.spacing) {
                            ForEach(row) { room in
                                WidgetRoomLink(room: room) {
                                    WidgetRoomDial(room: room, size: size)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: space.size.height)
            }
        }
    }

    /// Two rows of three leave a strip open on the small widget.
    private var hasSummary: Bool { !isWide && (5...6).contains(rooms.count) }

    private var summary: some View {
        let dueCount = rooms.reduce(0) { $0 + $1.dueCount }
        return VStack(alignment: .leading, spacing: 0) {
            Text("Home")
                .themeFont(.cardTitle, in: theme)
                .foregroundStyle(theme.primaryInk)
            Text(dueCount > 0 ? "\(dueCount) due" : "Nothing due")
                .themeFont(.caption, in: theme)
                .foregroundStyle(theme.secondaryInk)
                .contentTransition(.numericText(value: Double(dueCount)))
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    // MARK: Arrangement

    private var rows: [ArraySlice<WidgetRoom>] {
        var rest = rooms[...]
        return rowLengths.map { length in
            defer { rest = rest.dropFirst(length) }
            return rest.prefix(length)
        }
    }

    private var rowLengths: [Int] {
        if isWide { return [(rooms.count + 1) / 2, rooms.count / 2] }
        return switch rooms.count {
        case ...4: [2, 2]
        case ...6: [3, 3]
        case 7: [2, 3, 2]
        default: [3, 2, 3]
        }
    }

    private func dialSize(in space: CGSize) -> CGFloat {
        func share(of length: CGFloat, for count: Int) -> CGFloat {
            (length - Self.spacing * CGFloat(count - 1)) / CGFloat(count)
        }
        let columns = rowLengths.max() ?? 1
        return max(0, min(64, share(of: space.width, for: columns), share(of: space.height, for: rowLengths.count)))
    }
}
