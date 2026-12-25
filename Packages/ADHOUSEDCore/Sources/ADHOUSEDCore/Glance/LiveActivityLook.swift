import Foundation

/// The look a Live Activity is drawn in. It travels with the content, so a new theme reaches the Lock Screen like any
/// other change, and the widget extension never draws yesterday's colors.
public struct LiveActivityLook: Codable, Hashable, Sendable {
    var presetRaw: String
    var overrides: ThemeColorOverrides
    /// `nil` follows the system appearance.
    var prefersDark: Bool?

    // The shared icon and title views read these two from the preferences themselves. They are part of the look so that
    // choosing something else counts as a change and redraws the activity.
    var iconStyle: IconStylePreference
    var boldsWordStarts: Bool

    /// The look chosen in the app.
    static var current: LiveActivityLook {
        let preferences = ADHOUSEDPreferences.shared
        return LiveActivityLook(
            presetRaw: preferences.themePreset.rawValue,
            overrides: preferences.colorOverrides(for: preferences.themePreset),
            prefersDark: preferences.fixedAppearanceIsDark,
            iconStyle: preferences.iconStylePreference,
            boldsWordStarts: preferences.bionicReadingEnabled
        )
    }
}
