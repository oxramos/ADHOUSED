import SwiftUI

/// Things side by side. At accessibility text sizes they go below each other, because next to something else a text
/// would get about one word per line.
struct RowOrColumn<Content: View>: View {
    var alignment: VerticalAlignment = .center
    var spacing: CGFloat = 14
    var columnSpacing: CGFloat = 10
    @ViewBuilder let content: Content
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: columnSpacing))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
        layout { content }
    }
}
