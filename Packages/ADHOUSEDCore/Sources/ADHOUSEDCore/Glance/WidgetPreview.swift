#if os(iOS)
import SwiftUI

/// The app's widgets drawn with sample chores, for showing people what to expect in Settings.
public struct WidgetPreview: View {
    public enum Kind: CaseIterable, Sendable {
        case choresSmall
        case choresMedium
        case homeSmall
        case lockScreenCircular
        case lockScreenRectangular
    }

    private let kind: Kind

    public init(_ kind: Kind) {
        self.kind = kind
    }

    public var body: some View {
        EmptyView()
    }
}
#endif
