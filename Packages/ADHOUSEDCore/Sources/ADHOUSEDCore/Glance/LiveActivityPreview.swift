#if os(iOS)
import SwiftUI

/// The app's Live Activities drawn with sample chores, for showing people what to expect in Settings.
public struct LiveActivityPreview: View {
    public enum Kind: CaseIterable, Sendable {
        case today
        case timer
    }

    public enum Placement: Sendable {
        case lockScreen
        case dynamicIsland
    }

    private let kind: Kind
    private let placement: Placement

    public init(_ kind: Kind, placement: Placement = .lockScreen) {
        self.kind = kind
        self.placement = placement
    }

    public var body: some View {
        EmptyView()
    }
}
#endif
