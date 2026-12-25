import ADHOUSEDCore
import SwiftData
import SwiftUI

extension View {
    /// Passes changed settings on to widgets, the Lock Screen and scheduled reminders.
    func passesSettingsOn() -> some View {
        modifier(SettingsFollowUp())
    }
}

/// Waits for a pause first, so trying ten themes in a row updates the widgets once instead of ten times.
private struct SettingsFollowUp: ViewModifier {
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @State private var pending: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .onChange(of: OutsideSettings(preferences)) { schedule() }
            .onChange(of: scenePhase) { _, phase in
                if phase != .active { finishNow() }
            }
            .onDisappear(perform: finishNow)
    }

    private func schedule() {
        pending?.cancel()
        pending = Task {
            try? await Task.sleep(for: .milliseconds(800))
            if !Task.isCancelled { finishNow() }
        }
    }

    private func finishNow() {
        guard let pending else { return }
        pending.cancel()
        self.pending = nil
        TaskActionService.awaitableReconcileAndReloadWidgets(in: modelContext)
    }
}

/// The settings that show outside the app. A change to any of them is worth an update there.
private struct OutsideSettings: Equatable {
    private let theme: ThemePreset
    private let appearance: ColorSchemePreference
    private let overrides: [String: ThemeColorOverrides]
    private let lettering: DisplayLetteringStyle
    private let icons: IconStylePreference
    private let boldsWordStarts: Bool
    private let liveActivity: LiveActivityMode
    private let startsEachMorning: Bool
    private let showsBadge: Bool
    private let combinesReminders: Bool
    private let timerMinutes: Int

    init(_ preferences: ADHOUSEDPreferences) {
        theme = preferences.themePreset
        appearance = preferences.colorSchemePreference
        overrides = preferences.themeColorOverrides
        lettering = preferences.displayLetteringStyle
        icons = preferences.iconStylePreference
        boldsWordStarts = preferences.bionicReadingEnabled
        liveActivity = preferences.liveActivityMode
        startsEachMorning = preferences.startsLiveActivityEachMorning
        showsBadge = preferences.showsBadge
        combinesReminders = preferences.groupsNearbyReminders
        timerMinutes = preferences.defaultTimerMinutes
    }
}
