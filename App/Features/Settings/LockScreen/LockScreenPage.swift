import ADHOUSEDCore
import SwiftUI

/// What ADHOUSED shows outside the app: Live Activities, widgets and controls.
struct LockScreenPage: View {
    @Environment(ADHOUSEDPreferences.self) private var preferences

    var body: some View {
        SettingsForm {
            LiveActivitySection()
            PlacementSection()
        }
        .navigationTitle(SettingsPage.lockScreen.title)
        .onAppear { preferences.hasSeenWidgetGuide = true }
    }
}

private struct LiveActivitySection: View {
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(PermissionStatus.self) private var permissions
    @Environment(\.openURL) private var openURL

    var body: some View {
        @Bindable var preferences = preferences
        SettingsSection(
            "Live Activity",
            note: "Chores stay on your Lock Screen and in the Dynamic Island until they're done. Sticky chores include the ones with an alarm."
        ) {
            VStack(spacing: 10) {
                LiveActivityPreview(.today)
                if preferences.liveActivityMode != .off, !permissions.allowsLiveActivities { notice }
                SettingsCard {
                    SettingsPickerRow(
                        "Show",
                        selection: $preferences.liveActivityMode,
                        options: LiveActivityMode.allCases,
                        name: \.title
                    )
                    if preferences.liveActivityMode != .off {
                        SettingsToggleRow(
                            "Start it each morning",
                            detail: "Today's chores are on your Lock Screen when you get up.",
                            isOn: $preferences.startsLiveActivityEachMorning
                        )
                    }
                }
            }
            .animation(.snappy, value: preferences.liveActivityMode)
        }
    }

    private var notice: some View {
        let obstacle = ReminderObstacle.liveActivitiesOff
        return NoticeCard(systemImage: obstacle.systemImage, title: obstacle.title, message: obstacle.message) {
            Button(obstacle.fix.buttonTitle) {
                if let url = obstacle.fix.settingsURL { openURL(url) }
            }
            .buttonStyle(.ad(.primary, size: .small))
        }
    }
}

private struct PlacementSection: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var placesWithWidget: Set<PlacementGuide> = []

    var body: some View {
        SettingsSection("Put it where you'll see it") {
            VStack(spacing: 14) {
                WidgetShelf()
                SettingsCard {
                    ForEach(PlacementGuide.allCases) { guide in
                        SettingsLinkRow(
                            guide.title,
                            detail: placesWithWidget.contains(guide) ? "You have one" : guide.reason,
                            icon: .symbol(guide.systemImage),
                            to: .guide(guide)
                        )
                    }
                }
            }
        }
        // Read again when someone comes back from adding a widget.
        .task(id: scenePhase) { placesWithWidget = await PlacementGuide.placesWithWidget() }
    }
}

/// The widgets at their real size, side by side.
private struct WidgetShelf: View {
    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 14) {
                ForEach(WidgetPreview.Kind.allCases, id: \.self) { kind in
                    WidgetPreview(kind)
                }
            }
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }
}
