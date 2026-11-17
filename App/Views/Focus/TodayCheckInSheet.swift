import SwiftUI
import SwiftData
import ADHOUSEDCore

struct TodayCheckInSheet: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Bindable var session: AppSessionViewModel
    @Bindable var prefs: ADHOUSEDPreferences
    let snapshot: DashboardSnapshot
    let activeMember: HouseholdMember?

    @State private var selectedEnergy: DailyCapacity.Energy = .medium
    @State private var selectedMinutes: Int? = 15

    private let minuteOptions: [(value: Int?, label: String)] = [
        (5, "5m"),
        (15, "15m"),
        (30, "30m"),
        (45, "45m"),
        (nil, "No limit")
    ]

    private var previewCapacity: DailyCapacity {
        DailyCapacity(energy: selectedEnergy, minutesAvailable: selectedMinutes)
    }

    private var previewPlan: TodayPlanResult {
        DayPlanner.buildTodayPlan(
            from: snapshot.dueTodayAllForMe,
            capacity: previewCapacity,
            memberID: activeMember?.id
        )
    }

    var body: some View {
        ZStack {
            theme.canvasBackground.ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Label(theme.hudTag("TODAY CHECK-IN"), systemImage: "bolt.heart.fill")
                            .themeFont(.microTag, in: theme)
                            .foregroundStyle(theme.accentPrimary)
                        Spacer()
                        Button("Cancel") { dismiss() }
                            .themeFont(.subheadlineStrong, in: theme)
                            .foregroundStyle(theme.secondaryInk)
                            .frame(minHeight: 44)
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        SalientText(
                            "How's your battery today?",
                            style: .sectionTitle,
                            color: theme.primaryInk
                        )
                        Text("Pick what fits right now. Everything else stays quiet until tomorrow — no missed reminders.")
                            .themeFont(.caption, in: theme)
                            .foregroundStyle(theme.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    // 1. Energy level
                    VStack(alignment: .leading, spacing: 9) {
                        Text(theme.hudTag("YOUR ENERGY"))
                            .themeFont(.microTag, in: theme)
                            .foregroundStyle(theme.secondaryInk)

                        HStack(spacing: 8) {
                            ForEach(DailyCapacity.Energy.allCases) { level in
                                let chosen = selectedEnergy == level
                                Button {
                                    HapticsEngine.shared.playMechanicalTap()
                                    selectedEnergy = level
                                } label: {
                                    Text(level.shortChipLabel)
                                        .themeFont(.pillLabel, in: theme)
                                        .frame(maxWidth: .infinity)
                                        .frame(minHeight: 46)
                                }
                                .buttonStyle(
                                    TactileActionButtonStyle(
                                        fill: chosen ? theme.accentPrimary : theme.cardSurface,
                                        foreground: chosen ? theme.onAccentPrimary : theme.primaryInk
                                    )
                                )
                            }
                        }
                    }

                    // 2. Time budget
                    VStack(alignment: .leading, spacing: 9) {
                        Text(theme.hudTag("TIME AVAILABLE"))
                            .themeFont(.microTag, in: theme)
                            .foregroundStyle(theme.secondaryInk)

                        FlowChipLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                            ForEach(minuteOptions, id: \.label) { opt in
                                let chosen = selectedMinutes == opt.value
                                Button {
                                    HapticsEngine.shared.playMechanicalTap()
                                    selectedMinutes = opt.value
                                } label: {
                                    Text(opt.label)
                                        .themeFont(.pillLabel, in: theme)
                                        .padding(.horizontal, 14)
                                        .frame(minHeight: 44)
                                }
                                .buttonStyle(
                                    TactileActionButtonStyle(
                                        fill: chosen ? theme.accentSecondary : theme.cardSurface,
                                        foreground: chosen ? theme.onAccentSecondary : theme.primaryInk
                                    )
                                )
                            }
                        }
                    }

                    // 3. Live plan preview
                    let fitCount = previewPlan.planTaskIDs.count
                    let quietCount = previewPlan.quietDeferredTaskIDs.count
                    HStack(spacing: 10) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(theme.freshColor)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(
                                snapshot.dueTodayAllForMe.isEmpty
                                    ? "Nothing due today — setting a calm baseline."
                                    : "Today's Plan: \(fitCount) \(fitCount == 1 ? "chore" : "chores")"
                            )
                            .themeFont(.subheadlineStrong, in: theme)
                            .foregroundStyle(theme.primaryInk)

                            if quietCount > 0 {
                                Text("\(quietCount) \(quietCount == 1 ? "other" : "others") silenced gently until tomorrow.")
                                    .themeFont(.caption, in: theme)
                                    .foregroundStyle(theme.secondaryInk)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(13)
                    .adhousedCard(highlightTint: theme.freshColor, compact: true)
                }
                .padding(20)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 8) {
                    Button {
                        HapticsEngine.shared.playMechanicalTap()
                        prefs.dailyCapacity = previewCapacity
                        session.refreshWidgetsAndReminders(in: modelContext)
                        dismiss()
                    } label: {
                        Text("Apply Today's Plan")
                            .themeFont(.subheadlineStrong, in: theme)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(
                        TactileActionButtonStyle(
                            fill: theme.accentPrimary,
                            foreground: theme.onAccentPrimary
                        )
                    )

                    if prefs.activeDailyCapacity() != nil {
                        Button("Clear Check-In (Show All Due)") {
                            HapticsEngine.shared.playMechanicalTap()
                            prefs.dailyCapacity = nil
                            session.refreshWidgetsAndReminders(in: modelContext)
                            dismiss()
                        }
                        .themeFont(.captionStrong, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                        .frame(minHeight: 36)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 9)
                .padding(.bottom, 10)
                .background(theme.canvasBackground.opacity(0.95))
            }
        }
        .onAppear {
            if let existing = prefs.activeDailyCapacity() {
                selectedEnergy = existing.energy
                selectedMinutes = existing.minutesAvailable
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
