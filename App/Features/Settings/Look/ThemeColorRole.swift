import ADHOUSEDCore
import SwiftUI

/// A color of the theme that people can replace.
enum ThemeColorRole: CaseIterable, Identifiable {
    case background, cards, text, accent, secondAccent, fresh, due

    var id: Self { self }

    var title: String {
        switch self {
        case .background: "Background"
        case .cards: "Cards"
        case .text: "Text"
        case .accent: "Accent"
        case .secondAccent: "Second accent"
        case .fresh: "Fresh"
        case .due: "Due"
        }
    }

    /// What it's used for, when the name alone doesn't say.
    var detail: String? {
        switch self {
        case .background, .cards, .text: nil
        case .accent: "Buttons and links"
        case .secondAccent: "Gradients and small details"
        case .fresh: "Chores done not long ago"
        case .due: "Chores that need doing"
        }
    }

    /// The color as it looks now.
    var shown: KeyPath<ADHOUSEDThemeTokens, Color> {
        switch self {
        case .background: \.canvasBackground
        case .cards: \.cardSurface
        case .text: \.primaryInk
        case .accent: \.accentPrimary
        case .secondAccent: \.accentSecondary
        case .fresh: \.freshColor
        case .due: \.dueNowColor
        }
    }

    /// Someone's own color, or `nil` for the theme's.
    var custom: WritableKeyPath<ThemeColorOverrides, String?> {
        switch self {
        case .background: \.canvasBackgroundHex
        case .cards: \.cardSurfaceHex
        case .text: \.primaryInkHex
        case .accent: \.accentPrimaryHex
        case .secondAccent: \.accentSecondaryHex
        case .fresh: \.freshColorHex
        case .due: \.dueNowColorHex
        }
    }
}

extension ThemeColorOverrides {
    var hasCustomColors: Bool {
        ThemeColorRole.allCases.contains { self[keyPath: $0.custom] != nil }
    }

    /// Goes back to the theme's own colors. The font and corners stay as they are.
    mutating func removeCustomColors() {
        for role in ThemeColorRole.allCases { self[keyPath: role.custom] = nil }
    }
}

extension ADHOUSEDPreferences {
    /// What has been changed about the theme in use.
    var currentOverrides: ThemeColorOverrides {
        get { colorOverrides(for: themePreset) }
        set { setColorOverrides(newValue, for: themePreset) }
    }
}
