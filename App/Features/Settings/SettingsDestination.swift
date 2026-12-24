import ADHOUSEDCore
import Foundation

/// Everything Settings can push: the pages a link can open, and the ones that are only reached from inside them.
enum SettingsDestination: Hashable {
    case page(SettingsPage)
    case fineTune
    case colors
    case appIcon
    case focusFilter
    case guide(PlacementGuide)
    case person(UUID)
    case newPerson
    case sharing
    case archivedChores
    case startOver
}

extension SettingsPage {
    var title: String {
        switch self {
        case .look: "Look"
        case .reminders: "Reminders"
        case .lockScreen: "Lock Screen and widgets"
        case .household: "Home and people"
        case .chores: "Chores"
        case .breaks: "Breaks"
        case .about: "About"
        }
    }

    var systemImage: String {
        switch self {
        case .look: "paintpalette.fill"
        case .reminders: "bell.fill"
        case .lockScreen: "platter.2.filled.iphone"
        case .household: "house.fill"
        case .chores: "checklist"
        case .breaks: "beach.umbrella.fill"
        case .about: "info.circle.fill"
        }
    }
}
