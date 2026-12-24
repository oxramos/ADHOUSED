import ADHOUSEDCore
import SwiftUI

extension View {
    /// Puts the screen's title in the navigation bar once the header with the same title has scrolled away.
    func revealsTitle(_ title: String) -> some View {
        modifier(RevealingTitle(title: title))
    }
}

private struct RevealingTitle: ViewModifier {
    let title: String
    @State private var isHeaderGone = false
    @Environment(\.adhousedTheme) private var theme

    private static let headerHeight: CGFloat = 48

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top > Self.headerHeight
            } action: { _, isPastHeader in
                withAnimation(.easeOut(duration: 0.2)) { isHeaderGone = isPastHeader }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .themeFont(.cardTitle, in: theme)
                        .foregroundStyle(theme.primaryInk)
                        .lineLimit(1)
                        // The bar doesn't grow with the text.
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .opacity(isHeaderGone ? 1 : 0)
                        .accessibilityHidden(!isHeaderGone)
                }
            }
    }
}
