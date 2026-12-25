import SwiftUI

/// Cards two by two, each pair as tall as the taller one. One column at accessibility text sizes.
///
/// A card fills its place when its content has `maxWidth` and `maxHeight` of `.infinity`.
struct CardGrid<Item: Identifiable, Card: View>: View {
    private let items: [Item]
    private let card: (Item) -> Card
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(_ items: [Item], @ViewBuilder card: @escaping (Item) -> Card) {
        self.items = items
        self.card = card
    }

    var body: some View {
        let columns = dynamicTypeSize.isAccessibilitySize ? 1 : 2
        VStack(spacing: 10) {
            ForEach(Array(stride(from: 0, to: items.count, by: columns)), id: \.self) { start in
                HStack(spacing: 10) {
                    ForEach(items[start..<min(start + columns, items.count)]) { item in
                        card(item)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
