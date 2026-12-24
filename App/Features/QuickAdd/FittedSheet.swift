import SwiftUI

/// What takes up room in a sheet from top to bottom.
struct SheetHeights: Equatable {
    var navigationBar: CGFloat = 0
    var content: CGFloat = 0
    var bottomBar: CGFloat = 0

    var total: CGFloat { navigationBar + content + bottomBar }
}

extension View {
    /// Opens a sheet just as tall as what's in it. Pulling it up still makes it large.
    func fitsSheet(to heights: SheetHeights) -> some View {
        modifier(FittedSheet(height: heights.total))
    }
}

private struct FittedSheet: ViewModifier {
    let height: CGFloat
    /// It only grows. A sheet that changes its height back and forth while someone types is restless and hard to hit.
    @State private var tallest: CGFloat = 280
    @State private var isExpanded = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        content
            .presentationDetents([fitted, .large], selection: selection)
            .onChange(of: height) { _, height in
                if height > tallest { tallest = height }
            }
    }

    /// The largest text sizes need all the room there is.
    private var fitted: PresentationDetent {
        dynamicTypeSize.isAccessibilitySize ? .large : .height(tallest)
    }

    private var selection: Binding<PresentationDetent> {
        Binding { isExpanded ? .large : fitted } set: { isExpanded = $0 == .large }
    }
}
