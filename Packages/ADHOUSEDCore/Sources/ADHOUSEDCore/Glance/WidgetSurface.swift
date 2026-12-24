import SwiftUI

/// Where a widget is drawn. The system recolors widgets in some places and takes their card away in others.
public enum WidgetSurface: Sendable {
    /// On its own card, in the person's theme.
    case themed
    /// In full color but without a card, and read from further away: StandBy and CarPlay.
    case distant
    /// On a tinted or clear Home Screen, where only the opacity of a color is left.
    case tinted
    /// On the Lock Screen, where only the brightness of a color is left.
    case vibrant

    var isMonochrome: Bool { self == .tinted || self == .vibrant }
}

private struct WidgetSurfaceKey: EnvironmentKey {
    static let defaultValue = WidgetSurface.themed
}

public extension EnvironmentValues {
    var widgetSurface: WidgetSurface {
        get { self[WidgetSurfaceKey.self] }
        set { self[WidgetSurfaceKey.self] = newValue }
    }
}
