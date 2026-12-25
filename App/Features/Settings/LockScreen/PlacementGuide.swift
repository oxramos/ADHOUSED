import ADHOUSEDCore
import SwiftUI
import WidgetKit

/// Where ADHOUSED can live outside the app, and how to put it there.
enum PlacementGuide: CaseIterable, Identifiable {
    case homeScreen
    case lockScreen
    case controlCenter
    case actionButton

    var id: Self { self }

    var title: String {
        switch self {
        case .homeScreen: "Home Screen widget"
        case .lockScreen: "Lock Screen widget"
        case .controlCenter: "Control Center"
        case .actionButton: "Action button"
        }
    }

    var systemImage: String {
        switch self {
        case .homeScreen: "apps.iphone"
        case .lockScreen: "lock.iphone"
        case .controlCenter: "switch.2"
        case .actionButton: "button.horizontal.top.press"
        }
    }

    /// Why someone would want it there.
    var reason: String {
        switch self {
        case .homeScreen: "What's next, without opening the app"
        case .lockScreen: "How many chores are left, at a glance"
        case .controlCenter: "Start a timer or add a chore from any app"
        case .actionButton: "One press to start a timer"
        }
    }

    var steps: [String] {
        switch self {
        case .homeScreen:
            [
                "On your Home Screen, press and hold an empty spot until the apps wiggle.",
                "Tap Edit at the top, and then Add Widget.",
                "Search for ADHOUSED, choose a size and tap Add Widget."
            ]
        case .lockScreen:
            [
                "Lock your iPhone and wake it. Then press and hold the Lock Screen, and tap Customize.",
                "Choose the Lock Screen, and tap the space for widgets near the clock.",
                "Choose ADHOUSED, tap the widget you like and then Done."
            ]
        case .controlCenter:
            [
                "Open Control Center. On most iPhones, you swipe down from the top right corner.",
                "Press and hold an empty spot, and then tap Add a Control.",
                "Search for ADHOUSED and choose the one you want."
            ]
        case .actionButton:
            [
                "Open iOS Settings and choose Action Button.",
                "Swipe until you see Controls, and then tap Choose a Control.",
                "Search for ADHOUSED and choose what the button should do."
            ]
        }
    }

    /// The places that already have a widget. iOS doesn't say where a control was put, so those are never included.
    static func placesWithWidget() async -> Set<PlacementGuide> {
        guard let widgets = try? await WidgetCenter.shared.currentConfigurations() else { return [] }
        return Set(widgets.map { widget -> PlacementGuide in
            switch widget.family {
            case .accessoryCircular, .accessoryRectangular, .accessoryInline: .lockScreen
            default: .homeScreen
            }
        })
    }
}

struct PlacementGuidePage: View {
    let guide: PlacementGuide
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        SettingsForm {
            VStack(alignment: .leading, spacing: 14) {
                ChoreIconBadgeView(iconSymbol: guide.systemImage, tint: theme.accentInk, size: 56)
                Text(guide.reason)
                    .themeFont(.title, in: theme)
                    .foregroundStyle(theme.primaryInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(alignment: .leading, spacing: 8) {
                NumberedSteps(steps: guide.steps)
                if guide == .actionButton {
                    SettingsNote("The Action button is above the volume buttons. If your iPhone has a small switch there instead, it doesn't have one.")
                }
            }
        }
        .navigationTitle(guide.title)
    }
}
