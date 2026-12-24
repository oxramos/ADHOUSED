import ADHOUSEDCore
import SwiftUI

extension View {
    /// Keeps buttons at the bottom of a screen that scrolls. What scrolls by fades into the screen's own background
    /// before it gets there, so words in the bar are easy to read in every theme.
    func bottomBar(@ViewBuilder _ bar: () -> some View) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            bar().background { BottomBarBackground() }
        }
    }
}

private struct BottomBarBackground: View {
    @Environment(\.adhousedTheme) private var theme

    private static let fadeHeight: CGFloat = 24

    var body: some View {
        theme.canvasBackground
            .overlay(alignment: .top) {
                LinearGradient(
                    colors: [theme.canvasBackground.opacity(0), theme.canvasBackground],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: Self.fadeHeight)
                .offset(y: -Self.fadeHeight)
            }
            .ignoresSafeArea(edges: [.bottom, .horizontal])
            .allowsHitTesting(false)
    }
}
