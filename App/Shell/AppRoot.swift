import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Applies the theme, reacts to the app coming to the front, and decides between setup, the home and store recovery.
struct AppRoot: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(FocusTimerController.self) private var timer
    @Environment(SharedStore.self) private var store

    @State private var inbox = RouteInbox.shared
    @State private var incomingCopy: IncomingHomeCopy?

    var body: some View {
        content
            .environment(\.adhousedTheme, theme)
            .fontDesign(theme.fontDesign)
            .tint(theme.accentPrimary)
            .preferredColorScheme(preferredColorScheme)
            .onOpenURL(perform: open)
            .onChange(of: inbox.pending, initial: true) { followPendingRoute() }
            .onChange(of: scenePhase, initial: true) { _, phase in
                switch phase {
                case .active: becomeActive()
                case .background: BackgroundRefresh.schedule()
                default: break
                }
            }
            .modifier(HomeCopyPrompt(copy: $incomingCopy))
    }

    @ViewBuilder
    private var content: some View {
        if case .unavailable(let reason) = store.health {
            StoreRecoveryScreen(reason: reason)
        } else {
            HouseholdView()
        }
    }

    private var theme: ADHOUSEDThemeTokens {
        ADHOUSEDThemeTokens.resolve(
            preset: preferences.themePreset,
            colorScheme: preferences.fixedAppearanceIsDark.map { $0 ? .dark : .light } ?? systemColorScheme,
            overrides: preferences.colorOverrides(for: preferences.themePreset)
        )
    }

    /// Someone's own colors can turn a light theme dark, so system controls follow what the theme ended up as.
    private var preferredColorScheme: ColorScheme? {
        guard preferences.fixedAppearanceIsDark != nil else { return nil }
        return theme.isDark ? .dark : .light
    }

    private func becomeActive() {
        store.retry()
        preferences.reloadFromSharedDefaults()
        preferences.noteAppOpened()
        timer.reload()
        timer.reconcile(in: modelContext)
        followPendingRoute()
        guard store.health == .healthy else { return }
        Task {
            // On a slow connection someone may leave again before the sync is through, and the Live Activity can only
            // start while the app is in front.
            await ReminderCoordinator.shared.reconcileAll(in: modelContext)
            // The sharing screen shows what went wrong, and the service tries again by itself.
            try? await HouseholdCloudSyncService.shared.syncWithCloud(in: modelContext)
            timer.reconcile(in: modelContext)
            await ReminderCoordinator.shared.reconcileAll(in: modelContext)
        }
    }

    private func followPendingRoute() {
        guard store.health == .healthy, preferences.hasCompletedOnboarding, let route = inbox.take() else { return }
        session.open(route, in: modelContext)
    }

    private func open(_ url: URL) {
        if let route = AppRoute(url: url) {
            inbox.open(route)
        } else if ["adhoused", "json"].contains(url.pathExtension.lowercased()) {
            incomingCopy = IncomingHomeCopy(url: url)
        }
    }
}

/// Reads the household and hands one snapshot to every screen.
private struct HouseholdView: View {
    @Environment(AppSession.self) private var session
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Query(sort: \Household.createdAt) private var households: [Household]
    @Query(sort: \HouseholdMember.sortOrder) private var members: [HouseholdMember]
    @Query private var tasks: [ChoreTask]
    @Query(sort: \CompletionRecord.completedAt, order: .reverse) private var completions: [CompletionRecord]
    @Query(sort: \DeferralEvent.deferredAt, order: .reverse) private var deferrals: [DeferralEvent]

    var body: some View {
        content
            // During onboarding too, so that nothing is left in Spotlight after starting over.
            .modifier(SystemKnowsChores(chores: tasks))
    }

    @ViewBuilder
    private var content: some View {
        if !preferences.hasCompletedOnboarding && tasks.isEmpty {
            OnboardingFlow()
        } else {
            // Chores become due as time passes, not only when something is edited.
            TimelineView(.everyMinute) { timeline in
                AppShell(
                    home: HouseholdSnapshot.build(
                        from: .init(
                            households: households,
                            members: members,
                            tasks: tasks,
                            completions: completions,
                            deferrals: deferrals
                        ),
                        preferences: preferences,
                        filter: session.filter,
                        settling: session.settling,
                        passedOver: session.passedOver,
                        now: max(timeline.date, .now)
                    )
                )
            }
            .onAppear(perform: chooseActiveMember)
        }
    }

    private func chooseActiveMember() {
        if !members.contains(where: { $0.id == preferences.activeMemberID }) {
            preferences.activeMemberID = members.first?.id
        }
    }
}
