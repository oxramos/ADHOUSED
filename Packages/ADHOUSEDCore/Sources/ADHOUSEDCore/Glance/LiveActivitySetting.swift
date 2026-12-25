#if os(iOS)
import SwiftUI

/// What the place a Live Activity is drawn in allows.
struct LiveActivitySetting: Equatable, Sendable {
    /// On the Always On display.
    var isDimmed = false
    /// False on tinted and clear Lock Screens, where the system replaces every color with one of its own.
    var hasColor = true
    /// Time stands still at this moment in previews inside the app.
    var frozenTime: Date?

    /// A large filled shape would glare on a dimmed display, and hide the text on it where everything has one color.
    var isFlat: Bool { isDimmed || !hasColor }
}

private struct LiveActivitySettingKey: EnvironmentKey {
    static let defaultValue = LiveActivitySetting()
}

extension EnvironmentValues {
    var liveActivitySetting: LiveActivitySetting {
        get { self[LiveActivitySettingKey.self] }
        set { self[LiveActivitySettingKey.self] = newValue }
    }
}
#endif
