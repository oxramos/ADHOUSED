import SwiftUI
import SwiftData
import ADHOUSEDCore
#if canImport(WidgetKit)
import WidgetKit
#endif

struct RootDashboardView: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query private var households: [Household]
    @Query(sort: \HouseholdMember.sortOrder) private var members: [HouseholdMember]
    @Query private var tasks: [ChoreTask]
    @Query(sort: \CompletionRecord.completedAt, order: .reverse) private var completions: [CompletionRecord]
    @Query(sort: \DeferralEvent.deferredAt, order: .reverse) private var deferrals: [DeferralEvent]

    @Bindable var session: AppSessionViewModel
    @Bindable var prefs: ADHOUSEDPreferences

    private var household: Household? { households.first }

    private var activeMember: HouseholdMember? {
        if let activeID = prefs.activeMemberID,
           let matched = members.first(where: { $0.id == activeID }) {
            return matched
        }
        return members.first
    }

    private var hasActiveFilters: Bool {
        session.selectedRoom != nil || session.lowSpoonsFilterEnabled || (members.count > 1 && session.showEveryoneChores)
    }

    var body: some View {
        let snapshot = DashboardSnapshot.build(
            tasks: tasks,
            members: members,
            activeMember: activeMember,
            completions: completions,
            deferrals: deferrals,
            selectedRoom: session.selectedRoom,
            lowSpoonsOnly: session.lowSpoonsFilterEnabled,
            showEveryoneChores: session.showEveryoneChores,
            prefs: prefs
        )

        ZStack {
            // Subtle atmospheric canvas depth
            ZStack {
                theme.canvasBackground
                RadialGradient(
                    colors: [
                        theme.accentPrimary.opacity(theme.isDark ? 0.08 : 0.045),
                        Color.clear
                    ],
                    center: .topTrailing,
                    startRadius: 20,
                    endRadius: 340
                )
            }
            .ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: prefs.quietModeEnabled ? 14 : 15) {
                    DashboardHeaderView(
                        session: session,
                        prefs: prefs,
                        household: household,
                        members: members,
                        activeMember: activeMember,
                        snapshot: snapshot
                    )

                    BreakStatusBanner(
                        session: session,
                        prefs: prefs,
                        household: household
                    )

                    FreshStartBanner(
                        session: session,
                        prefs: prefs,
                        overdueCount: snapshot.overdueCount
                    )

                    if !prefs.quietModeEnabled || hasActiveFilters {
                        DashboardFilterBar(
                            session: session,
                            prefs: prefs,
                            members: members,
                            snapshot: snapshot
                        )
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    if prefs.quietModeEnabled {
                        SpotlightAndRoomsView(
                            session: session,
                            snapshot: snapshot,
                            members: members,
                            activeMember: activeMember,
                            isQuietMode: true
                        )
                    } else {
                        switch prefs.layoutMode {
                        case .spotlightAndRooms:
                            SpotlightAndRoomsView(
                                session: session,
                                snapshot: snapshot,
                                members: members,
                                activeMember: activeMember,
                                isQuietMode: false
                            )
                        case .freshnessBatteryStream:
                            FreshnessBatteryStreamView(
                                session: session,
                                snapshot: snapshot,
                                members: members,
                                activeMember: activeMember
                            )
                        }

                        momentumPulseStrip(snapshot: snapshot)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 16)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                DashboardBottomDock(
                    session: session,
                    householdID: household?.id ?? UUID(),
                    members: members,
                    activeUnarchivedTasks: snapshot.activeUnarchivedTasks
                )
            }
        }
        .sheet(isPresented: $session.presentingPickOneSheet) {
            PickOneFocusSheet(
                session: session,
                snapshot: snapshot,
                activeMember: activeMember
            )
            .themedSheet(theme)
        }
        .sheet(isPresented: $session.presentingTodayCheckInSheet) {
            TodayCheckInSheet(
                session: session,
                prefs: prefs,
                snapshot: snapshot,
                activeMember: activeMember
            )
            .themedSheet(theme)
        }
        .sheet(isPresented: $session.presentingNewTaskSheet) {
            TaskEditorSheet(existingTask: nil, members: members, householdID: household?.id ?? UUID())
                .themedSheet(theme)
        }
        .sheet(item: $session.editingTask) { task in
            TaskEditorSheet(existingTask: task, members: members, householdID: task.householdID)
                .themedSheet(theme)
        }
        .sheet(item: $session.deferringTask) { task in
            DeferTaskSheet(
                task: task,
                onStartTwoMinuteSprintInstead: {
                    session.deferringTask = nil
                    session.startBeatTheClockSprint(for: task, minutes: 2)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        session.presentingSprintSheetForTask = task
                    }
                },
                onOpenVacationBreakMode: {
                    session.deferringTask = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        session.presentingVacationBreakSheet = true
                    }
                }
            )
            .themedSheet(theme)
        }
        .sheet(isPresented: $session.presentingVacationBreakSheet) {
            VacationBreakSheet(session: session, prefs: prefs)
                .themedSheet(theme)
        }
        .sheet(item: $session.presentingSprintSheetForTask) { task in
            SprintTimerOverlayView(session: session, task: task)
                .themedSheet(theme)
        }
        .sheet(isPresented: $session.presentingSettingsSheet) {
            HouseholdAndThemeSettingsView(session: session, prefs: prefs)
                .themedSheet(theme)
        }
        .sheet(isPresented: $session.presentingStarterCatalogSheet) {
            ChoreCatalogSheet(session: session, prefs: prefs, members: members, householdID: household?.id ?? UUID())
                .themedSheet(theme)
        }
        .sheet(isPresented: $session.presentingPartnerSharingSheet) {
            PartnerSharingSheet(session: session, prefs: prefs)
                .themedSheet(theme)
        }
        .sheet(item: $session.customizingThemePreset) { preset in
            ThemeColorCustomizerSheet(preset: preset, prefs: prefs)
        }
        .sheet(isPresented: $session.presentingWeeklyWinsSheet) {
            WeeklyWinsSheet(recap: snapshot.weeklyWins, members: members)
                .themedSheet(theme)
        }
        .onAppear {
            if prefs.activeMemberID == nil, let first = members.first {
                prefs.activeMemberID = first.id
            }
        }
    }

    // MARK: - Subtle Weekly Progress Card (Tap for Weekly Wins Recap)

    private func momentumPulseStrip(snapshot: DashboardSnapshot) -> some View {
        let stats = FreshnessCalculator.momentumStats(completions: completions)

        return Button {
            HapticsEngine.shared.playMechanicalTap()
            session.presentingWeeklyWinsSheet = true
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(theme.hudTag("THIS WEEK"))
                            .themeFont(.microTag, in: theme)
                            .foregroundStyle(theme.accentPrimary)
                        Text("· Tap for Wins")
                            .themeFont(.microTag, in: theme)
                            .foregroundStyle(theme.secondaryInk)
                    }
                    SalientText(
                        stats.headline,
                        style: .captionStrong,
                        color: theme.primaryInk,
                        lineLimit: nil
                    )
                }
                Spacer(minLength: 8)
                HStack(spacing: 5) {
                    ForEach(Array(stats.recent7DayActivityDots.enumerated()), id: \.offset) { _, active in
                        Circle()
                            .fill(active ? theme.accentPrimary : theme.canvasSecondary)
                            .frame(width: 8.5, height: 8.5)
                            .overlay {
                                Circle()
                                    .strokeBorder(theme.borderInk.opacity(0.6), lineWidth: 0.6)
                            }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .adhousedCard(compact: true)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("This week's wins: \(stats.headline). Double tap for full weekly recap.")
    }
}
