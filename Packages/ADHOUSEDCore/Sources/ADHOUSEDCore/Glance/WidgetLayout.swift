import SwiftUI

/// The shapes a widget comes in. Kept apart from WidgetKit's families, so that the app can draw the same views in its
/// previews.
public enum WidgetLayout: Sendable {
    case small
    case medium
    case large
    /// The tall one that takes up most of a Home Screen page.
    case extraLarge
    case rectangular
    case circular
    case inline

    /// Whether the widget only has room for one chore, so that a tap anywhere can open that chore.
    var showsOneChore: Bool {
        switch self {
        case .small, .rectangular: true
        case .medium, .large, .extraLarge, .circular, .inline: false
        }
    }

    /// Widgets can't scroll or grow, so past this size text would only be cut off.
    var largestTextSize: DynamicTypeSize {
        switch self {
        case .small, .rectangular, .circular, .inline: .xxxLarge
        case .medium, .large, .extraLarge: .accessibility2
        }
    }
}
