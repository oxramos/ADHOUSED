import SwiftUI
import SwiftData
import ADHOUSEDCore

struct DashboardHeaderView: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext

    @Bindable var session: AppSessionViewModel
    @Bindable var prefs: ADHOUSEDPreferences
    let household: Household?
    let members: [HouseholdMember]
    let activeMember: HouseholdMember?
    let snapshot: DashboardSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Row 1: Household & Member Selector on Left + Check-In & Calm Utility Cluster on Right
            HStack(alignment: .center, spacing: 6) {
                Menu {
                    if !members.isEmpty {
                        Section("Who is using this iPhone?") {
                            ForEach(members) { member in
                                Button {
                                    HapticsEngine.shared.playMechanicalTap()
                                    prefs.activeMemberID = member.id
                                    session.refreshWidgetsAndReminders(in: modelContext)
                                } label: {
                                    Label(
                                        "\(member.emoji) \(member.displayName)",
                                        systemImage: activeMember?.id == member.id ? "checkmark.circle.fill" : "circle"
                                    )
                                }
                            }
                        }
                    }
                    Divider()
                    Button {
                        session.presentingPartnerSharingSheet = true
                    } label: {
                        Label("Invite Partner / iCloud Sharing…", systemImage: "icloud.and.arrow.up.fill")
                    }
                } label: {
                    HStack(spacing: 5) {
                        if theme.isTerminalHUD || theme.usesOmarchyBlockLettering {
                            OmarchyPrismEmblemView(
                                primary: theme.accentPrimary,
                                secondary: theme.accentSecondary,
                                height: 11
                            )
                            .fixedSize()
                        } else {
                            Text(activeMember?.emoji ?? "🏠")
                                .font(.system(size: 13))
                        }

                        Text(householdMemberKickerLabel)
                            .themeFont(.microTag, in: theme)
                            .foregroundStyle(theme.primaryInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)

                        Image(systemName: "chevron.down")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(theme.secondaryInk)
                    }
                    .padding(.horizontal, 9)
                    .frame(height: 36)
                    .adhousedCard(compact: true)
                }
                .accessibilityLabel("Switch member or invite partner via iCloud")

                Spacer(minLength: 4)

                // Right Cluster: Today Check-in + Quiet + Break + Settings
                HStack(spacing: 5) {
                    let activeCap = snapshot.activeCapacity
                    Button {
                        HapticsEngine.shared.playMechanicalTap()
                        session.presentingTodayCheckInSheet = true
                    } label: {
                        HStack(spacing: 4) {
                            if activeCap == nil {
                                Image(systemName: "bolt.heart.fill")
                                    .font(.system(size: 11, weight: .bold))
                            }
                            Text(activeCap?.chipSummary ?? "Today")
                                .themeFont(.pillLabel, in: theme)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .foregroundStyle(activeCap != nil ? theme.onAccentPrimary : theme.primaryInk)
                        .padding(.horizontal, 10)
                        .frame(height: 36)
                        .background(
                            RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 7 : 99, style: .continuous)
                                .fill(activeCap != nil ? theme.accentPrimary : theme.cardSurface)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 7 : 99, style: .continuous)
                                .strokeBorder(activeCap != nil ? theme.accentPrimary : theme.borderInk, lineWidth: 1.0)
                        }
                    }
                    .buttonStyle(.plain)
                    .fixedSize(horizontal: true, vertical: false)
                    .accessibilityLabel(activeCap != nil ? "Today's plan: \(activeCap!.chipSummary). Tap to change." : "How's today check-in")

                    Button {
                        HapticsEngine.shared.playMechanicalTap()
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                            prefs.quietModeEnabled.toggle()
                        }
                    } label: {
                        Image(systemName: prefs.quietModeEnabled ? "leaf.fill" : "leaf")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(prefs.quietModeEnabled ? theme.onAccentPrimary : theme.primaryInk)
                            .frame(width: 36, height: 36)
                            .background(
                                RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 7 : 99, style: .continuous)
                                    .fill(prefs.quietModeEnabled ? theme.accentPrimary : theme.cardSurface)
                            )
                            .overlay {
                                RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 7 : 99, style: .continuous)
                                    .strokeBorder(
                                        prefs.quietModeEnabled ? theme.accentPrimary : theme.borderInk,
                                        lineWidth: 1.0
                                    )
                            }
                    }
                    .buttonStyle(.plain)
                    .fixedSize()
                    .accessibilityLabel(prefs.quietModeEnabled ? "Exit Quiet Mode" : "Switch to Quiet Minimal Mode")

                    let hasActivePause = prefs.activeVacationBreak() != nil || household?.isCurrentlyPausedAway() == true
                    let hasUpcomingBreak = prefs.nextUpcomingVacationBreak() != nil
                    Button {
                        HapticsEngine.shared.playMechanicalTap()
                        session.presentingVacationBreakSheet = true
                    } label: {
                        Image(systemName: hasActivePause ? "pause.circle.fill" : (hasUpcomingBreak ? "calendar.badge.clock" : "suitcase.rolling.fill"))
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(hasActivePause ? theme.warmingColor : (hasUpcomingBreak ? theme.accentPrimary : theme.primaryInk))
                            .frame(width: 36, height: 36)
                            .adhousedCard(highlightTint: hasActivePause ? theme.warmingColor : nil, compact: true)
                    }
                    .fixedSize()
                    .accessibilityLabel("Vacation and Break Mode")

                    Button {
                        HapticsEngine.shared.playMechanicalTap()
                        session.presentingSettingsSheet = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(theme.primaryInk)
                            .frame(width: 36, height: 36)
                            .adhousedCard(compact: true)
                    }
                    .fixedSize()
                    .accessibilityLabel("Settings and Themes")
                }
                .fixedSize(horizontal: true, vertical: false)
            }

            // Row 2: Greeting + Time-Blindness Effort Summary (No theme noise)
            DimensionalHeroTitleView(
                title: greetingTitle,
                subtitle: heroSubtitleText,
                lineLimit: 2
            )
            .padding(.top, 2)

            // Row 3: Compact "Your Next Thing" 1-tap starter bar when not in Quiet mode
            if !prefs.quietModeEnabled, let nextTask = snapshot.nextFocusCandidate {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.turn.down.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(theme.accentPrimary)

                    VStack(alignment: .leading, spacing: 1) {
                        Text("NEXT UP · ~\(nextTask.estimatedMinutes)M")
                            .themeFont(.microTag, in: theme)
                            .foregroundStyle(theme.accentPrimary)
                        Text(nextTask.title)
                            .themeFont(.captionStrong, in: theme)
                            .foregroundStyle(theme.primaryInk)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    Button {
                        HapticsEngine.shared.playMechanicalTap()
                        session.startBeatTheClockSprint(for: nextTask, minutes: 2)
                        session.presentingSprintSheetForTask = nextTask
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 9.5, weight: .bold))
                            Text("Start 2m")
                                .themeFont(.microTag, in: theme)
                        }
                        .padding(.horizontal, 10)
                        .frame(minHeight: 32)
                    }
                    .buttonStyle(TactileActionButtonStyle(fill: theme.accentPrimary, foreground: theme.onAccentPrimary))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .adhousedCard(highlightTint: theme.accentPrimary, compact: true)
            }
        }
    }

    private var householdMemberKickerLabel: String {
        let homeName = (household?.name.isEmpty == false ? household!.name : "Our Home").uppercased()
        if let member = activeMember, !member.displayName.isEmpty {
            if theme.isTerminalHUD || theme.usesOmarchyBlockLettering {
                return "\(member.emoji) \(member.displayName.uppercased()) · \(homeName)"
            }
            return "\(member.displayName.uppercased()) · \(homeName)"
        }
        return homeName
    }

    private var greetingTitle: String {
        if let name = activeMember?.displayName, !name.isEmpty {
            return "\(name)'s Chores"
        }
        return "Home Chores"
    }

    private var heroSubtitleText: String {
        let count = snapshot.actionableDueTodayCount
        let mins = snapshot.actionableDueTodayMinutes
        if prefs.quietModeEnabled {
            return count == 0
                ? "Quiet view · all caught up today"
                : "Quiet view · \(count) due today (~\(mins)m total)"
        }
        if snapshot.activeCapacity != nil {
            return count == 0
                ? "Today's plan is clear"
                : "Today's plan · \(count) \(count == 1 ? "chore" : "chores") (~\(mins) min)"
        }
        return count == 0
            ? "All caught up today"
            : "\(count) due today · ~\(mins) min total"
    }
}
