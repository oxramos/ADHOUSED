import SwiftUI
import SwiftData
import ADHOUSEDCore

enum ChoreCardDisplayStyle {
    case quietMinimalRow
    case spotlightCard
    case batteryStreamRow
}

struct ChoreTaskCardView: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext

    @Bindable var session: AppSessionViewModel
    let task: ChoreTask
    let snapshot: TaskFreshnessSnapshot
    let members: [HouseholdMember]
    let activeMember: HouseholdMember?
    let displayStyle: ChoreCardDisplayStyle
    var learnedInsight: LearnedDurationInsight? = nil
    var cadenceSuggestion: AdaptiveCadenceSuggestion? = nil

    private var membersByID: [UUID: HouseholdMember] {
        Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0) })
    }

    private var responsibleMember: HouseholdMember? {
        task.responsibleMemberID.flatMap { membersByID[$0] }
    }

    private var claimedMember: HouseholdMember? {
        task.activeClaimedByMemberID().flatMap { membersByID[$0] }
    }

    private var canClaimForTaking: Bool {
        snapshot.isOpenFlexiblePickup ||
        task.activeClaimedByMemberID() != nil ||
        (snapshot.isActionableToday && task.assignmentMode == .anyone && members.count > 1)
    }

    private var lastCompletedMember: HouseholdMember? {
        task.lastCompletedByMemberID.flatMap { membersByID[$0] }
    }

    var body: some View {
        switch displayStyle {
        case .quietMinimalRow:
            quietMinimalBody
        case .spotlightCard, .batteryStreamRow:
            standardCardBody
        }
    }

    // MARK: - 1. Quiet / Minimal Mode Row (Low-Noise, Breathable, Zero Clutter)

    private var quietMinimalBody: some View {
        let roomColor = theme.roomAccent(for: task.room)
        let stageColor = theme.color(for: snapshot.stage)
        let hasWidgetUndoGrace = task.hasActiveUndoGraceWindow()

        return HStack(alignment: .center, spacing: 12) {
            ChoreIconBadgeView(
                iconSymbol: task.iconSymbol,
                tint: roomColor,
                size: 40
            )

            VStack(alignment: .leading, spacing: 3) {
                SalientText(
                    task.title,
                    style: .cardTitle,
                    color: theme.primaryInk,
                    lineLimit: nil
                )

                if !hasWidgetUndoGrace && !task.firstStep.isEmpty && (snapshot.isActionableToday || snapshot.isOpenFlexiblePickup) {
                    Text("▶ Start by: \(task.firstStep)")
                        .themeFont(.caption, in: theme)
                        .foregroundStyle(theme.accentPrimary)
                        .lineLimit(2)
                }

                Text(hasWidgetUndoGrace ? "Marked done · Tap Undo to revert" : quietSubtitleLine)
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(hasWidgetUndoGrace ? theme.freshColor : theme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .layoutPriority(1)

            Spacer(minLength: 4)

            Menu {
                choreContextMenuItems
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(theme.secondaryInk)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .fixedSize()
            .accessibilityLabel("More actions for \(task.title)")

            Button {
                if hasWidgetUndoGrace {
                    session.undoWidgetGraceCompletion(for: task, in: modelContext)
                } else {
                    session.triggerCompletionWithToast(task: task, in: modelContext)
                }
            } label: {
                Image(systemName: hasWidgetUndoGrace ? "arrow.uturn.backward" : (snapshot.isActionableToday ? "checkmark" : "arrow.clockwise"))
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(hasWidgetUndoGrace ? theme.onFresh : (snapshot.isActionableToday ? theme.onAccentPrimary : theme.primaryInk))
                    .frame(width: 44, height: 44)
                    .background(
                        Circle()
                            .fill(hasWidgetUndoGrace ? theme.freshColor : (snapshot.isActionableToday ? theme.accentPrimary : theme.canvasSecondary))
                    )
                    .overlay {
                        Circle()
                            .strokeBorder(
                                hasWidgetUndoGrace ? theme.freshColor.opacity(0.4) : (snapshot.isActionableToday ? theme.accentPrimary.opacity(0.4) : theme.borderInk),
                                lineWidth: 1.0
                            )
                    }
            }
            .buttonStyle(.plain)
            .fixedSize()
            .accessibilityLabel(hasWidgetUndoGrace ? "Undo \(task.title)" : "Mark \(task.title) done")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .adhousedCard(
            leadingStripe: hasWidgetUndoGrace ? theme.freshColor : (snapshot.isActionableToday ? stageColor : nil),
            compact: true
        )
        .accessibilityElement(children: .contain)
    }

    private var quietSubtitleLine: String {
        var parts: [String] = [task.room.shortTitle, "~\(task.estimatedMinutes) min"]
        if let turn = turnBadgeText {
            parts.append(turn)
        }
        return parts.joined(separator: " · ")
    }

    // MARK: - 2. Standard Focus & Battery Card (3 Calm Scannable Zones)

    private var standardCardBody: some View {
        let stageColor = theme.color(for: snapshot.stage)
        let roomColor = theme.roomAccent(for: task.room)
        let hasWidgetUndoGrace = task.hasActiveUndoGraceWindow()
        let isActionable = snapshot.isActionableToday
        let isOpenPickup = snapshot.isOpenFlexiblePickup
        let isPrimaryDoneReady = isActionable || isOpenPickup || hasWidgetUndoGrace

        return VStack(alignment: .leading, spacing: 11) {
            // ZONE 1: Icon + Kicker & Full-Wrapping Title + Primary 1-Tap Complete
            HStack(alignment: .top, spacing: 12) {
                ChoreIconBadgeView(
                    iconSymbol: task.iconSymbol,
                    tint: roomColor,
                    size: 44
                )

                VStack(alignment: .leading, spacing: 4) {
                    // Clean Scannable Kicker: Room Pill + Effort/Time + Optional Turn / When Able
                    FlowChipLayout(horizontalSpacing: 6, verticalSpacing: 4) {
                        Text(task.room.shortTitle.uppercased())
                            .themeFont(.microTag, in: theme)
                            .foregroundStyle(roomColor)
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2.5)
                            .background(
                                RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 4 : 6, style: .continuous)
                                    .fill(roomColor.opacity(theme.isDark ? 0.16 : 0.11))
                            )
                            .fixedSize(horizontal: true, vertical: false)

                        if task.isFlexibleWhenAble {
                            Text("WHEN ABLE")
                                .themeFont(.microTag, in: theme)
                                .foregroundStyle(theme.accentSecondary)
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2.5)
                                .background(
                                    RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 4 : 6, style: .continuous)
                                        .fill(theme.accentSecondary.opacity(theme.isDark ? 0.18 : 0.12))
                                )
                                .fixedSize(horizontal: true, vertical: false)
                        }

                        HStack(spacing: 3.5) {
                            Image(systemName: task.energyLevel.symbolName)
                                .font(.system(size: 9, weight: .bold))
                            Text(
                                learnedInsight != nil
                                    ? "~\(task.estimatedMinutes)m (usually ~\(learnedInsight!.suggestedMinutes)m)"
                                    : "~\(task.estimatedMinutes)m · \(task.energyLevel.badgeText)"
                            )
                            .themeFont(.captionStrong, in: theme)
                        }
                        .foregroundStyle(task.isQuickLowSpoonWin ? theme.freshColor : theme.secondaryInk)
                        .padding(.vertical, 1.5)
                        .fixedSize(horizontal: true, vertical: false)

                        if let turnLabel = turnBadgeText {
                            Text("· \(turnLabel)")
                                .themeFont(.captionStrong, in: theme)
                                .foregroundStyle(theme.accentSecondary)
                                .padding(.vertical, 1.5)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                    }

                    SalientText(
                        task.title,
                        style: .cardTitle,
                        color: theme.primaryInk,
                        lineLimit: nil
                    )

                    if !task.firstStep.isEmpty && !hasWidgetUndoGrace {
                        HStack(alignment: .top, spacing: 5) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(theme.accentPrimary)
                                .padding(.top, 3)
                            Text("Start by: \(task.firstStep)")
                                .themeFont(.caption, in: theme)
                                .foregroundStyle(theme.secondaryInk)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .layoutPriority(1)

                Spacer(minLength: 4)

                // Tactile 1-Tap Complete / Widget Undo Button (Prominent for Due/Open Pickup/Undo, Calm for Not-Due-Yet)
                Button {
                    if hasWidgetUndoGrace {
                        session.undoWidgetGraceCompletion(for: task, in: modelContext)
                    } else {
                        session.triggerCompletionWithToast(task: task, in: modelContext)
                    }
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: hasWidgetUndoGrace ? "arrow.uturn.backward" : (isPrimaryDoneReady ? "checkmark" : "checkmark.circle"))
                            .font(.system(size: isPrimaryDoneReady ? 15 : 13.5, weight: .black))
                        Text(hasWidgetUndoGrace ? "Undo" : (isPrimaryDoneReady ? "Done" : "Log"))
                            .themeFont(.microTag, in: theme)
                            .lineLimit(1)
                    }
                    .frame(width: isPrimaryDoneReady ? 50 : 46, height: isPrimaryDoneReady ? 50 : 44)
                }
                .buttonStyle(
                    TactileActionButtonStyle(
                        fill: hasWidgetUndoGrace
                            ? theme.freshColor
                            : (isActionable
                                ? theme.accentPrimary
                                : (isOpenPickup ? theme.accentSecondary : theme.canvasSecondary)),
                        foreground: hasWidgetUndoGrace
                            ? theme.onFresh
                            : (isActionable
                                ? theme.onAccentPrimary
                                : (isOpenPickup ? theme.onAccentSecondary : theme.primaryInk)),
                        cornerRadius: theme.isTerminalHUD ? 8 : 14
                    )
                )
                .overlay {
                    CompletionBurstView(
                        isActive: session.celebratingTaskID == task.id,
                        tint: theme.freshColor
                    )
                }
                .contextMenu {
                    if !hasWidgetUndoGrace {
                        Button {
                            session.triggerPartialCompletionWithToast(task: task, in: modelContext)
                        } label: {
                            Label("Did Some (Partial Credit)", systemImage: "battery.50percent")
                        }
                    }
                }
                .fixedSize()
                .accessibilityLabel(hasWidgetUndoGrace ? "Undo \(task.title)" : "Mark \(task.title) done")
            }

            // ZONE 2: Integrated Freshness Bar + Status Context + Quick Timer & Menu
            switch displayStyle {
            case .spotlightCard, .quietMinimalRow:
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .center, spacing: 6) {
                        Circle()
                            .fill(isOpenPickup ? theme.accentSecondary : stageColor)
                            .frame(width: 6.5, height: 6.5)

                        Text(statusAndAttributionSummary)
                            .themeFont(.caption, in: theme)
                            .foregroundStyle(theme.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                            .layoutPriority(1)

                        Spacer(minLength: 4)

                        trailingTimerAndMenuCluster
                    }

                    CompactFreshnessBar(snapshot: snapshot, height: 6.5)
                }

            case .batteryStreamRow:
                HStack(alignment: .center, spacing: 10) {
                    LargeBatteryCellGauge(snapshot: snapshot)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(isOpenPickup ? "Open · Pick Up When Able" : "\(Int(round(snapshot.batteryFill * 100)))% · \(snapshot.stage.label)")
                            .themeFont(.captionStrong, in: theme)
                            .foregroundStyle(isOpenPickup ? theme.accentSecondary : stageColor)
                        Text(attributionAndCadenceLine)
                            .themeFont(.caption, in: theme)
                            .foregroundStyle(theme.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .layoutPriority(1)

                    Spacer(minLength: 4)

                    trailingTimerAndMenuCluster
                }
            }

            // ZONE 3: Gentle Micro-Sprint / Resize Nudge (Only if Postponed 2+ Times)
            if task.deferralCount >= 2 && isActionable {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(theme.warmingColor)
                    Text("Keeps slipping — try a 2m start or make it smaller?")
                        .themeFont(.captionStrong, in: theme)
                        .foregroundStyle(theme.primaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Button {
                        session.editingTask = task
                    } label: {
                        Text("Edit")
                            .themeFont(.microTag, in: theme)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5.5)
                    }
                    .buttonStyle(
                        TactileActionButtonStyle(
                            fill: theme.cardElevatedSurface,
                            foreground: theme.primaryInk,
                            cornerRadius: theme.isTerminalHUD ? 6 : 8
                        )
                    )
                    Button {
                        session.startBeatTheClockSprint(for: task, minutes: 2)
                        session.presentingSprintSheetForTask = task
                    } label: {
                        Text("2m Timer")
                            .themeFont(.microTag, in: theme)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5.5)
                    }
                    .buttonStyle(
                        TactileActionButtonStyle(
                            fill: theme.warmingColor,
                            foreground: theme.onWarming,
                            cornerRadius: theme.isTerminalHUD ? 6 : 8
                        )
                    )
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7.5)
                .background(
                    RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 6 : 10, style: .continuous)
                        .fill(theme.warmingColor.opacity(theme.isDark ? 0.16 : 0.12))
                )
            }

            // ZONE 4: Adaptive Cadence Suggestion (when real intervals are consistently longer)
            if let suggestion = cadenceSuggestion, isActionable {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 6) {
                        Image(systemName: "wand.and.stars")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(theme.accentSecondary)
                        Text(suggestion.promptText)
                            .themeFont(.captionStrong, in: theme)
                            .foregroundStyle(theme.primaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    HStack(spacing: 8) {
                        Button {
                            HapticsEngine.shared.playMechanicalTap()
                            task.intervalUnit = .days
                            task.intervalCount = suggestion.suggestedIntervalDays
                            task.updatedAt = .now
                            try? modelContext.save()
                            TaskActionService.awaitableReconcileAndReloadWidgets(in: modelContext)
                        } label: {
                            Text("Switch to \(suggestion.suggestedIntervalDays)d")
                                .themeFont(.microTag, in: theme)
                                .padding(.horizontal, 10)
                                .frame(minHeight: 30)
                        }
                        .buttonStyle(
                            TactileActionButtonStyle(
                                fill: theme.accentSecondary,
                                foreground: theme.onAccentSecondary,
                                cornerRadius: theme.isTerminalHUD ? 6 : 8
                            )
                        )

                        Button {
                            HapticsEngine.shared.playMechanicalTap()
                            task.cadenceSuggestionDismissedUntil = Date().addingTimeInterval(30 * 86_400)
                            task.updatedAt = .now
                            try? modelContext.save()
                        } label: {
                            Text("Keep \(suggestion.currentIntervalDays)d")
                                .themeFont(.microTag, in: theme)
                                .foregroundStyle(theme.secondaryInk)
                                .padding(.horizontal, 9)
                                .frame(minHeight: 30)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 6 : 10, style: .continuous)
                        .fill(theme.accentSecondary.opacity(theme.isDark ? 0.15 : 0.10))
                )
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 13)
        .adhousedCard(
            highlightTint: isActionable ? stageColor : (isOpenPickup ? theme.accentSecondary : nil),
            leadingStripe: isActionable ? stageColor : (isOpenPickup ? theme.accentSecondary : nil),
            compact: !isActionable && !isOpenPickup
        )
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Mark Done") {
            session.triggerCompletionWithToast(task: task, in: modelContext)
        }
        .accessibilityAction(named: "Did Some (Partial Credit)") {
            session.triggerPartialCompletionWithToast(task: task, in: modelContext)
        }
        .accessibilityAction(named: "Start 2-Minute Timer") {
            session.startBeatTheClockSprint(for: task, minutes: 2)
            session.presentingSprintSheetForTask = task
        }
        .accessibilityAction(named: "Snooze or Skip") {
            session.deferringTask = task
        }
    }

    private var trailingTimerAndMenuCluster: some View {
        HStack(spacing: 2) {
            if canClaimForTaking {
                Button {
                    HapticsEngine.shared.playMechanicalTap()
                    _ = try? TaskActionService.toggleTaskClaim(
                        taskID: task.id,
                        byMemberID: activeMember?.id,
                        in: modelContext
                    )
                    HouseholdCloudSyncService.shared.pushChangesIfConnected(in: modelContext)
                } label: {
                    HStack(spacing: 3.5) {
                        if let claimer = claimedMember {
                            Text(claimer.emoji)
                                .font(.system(size: 11))
                            Text(claimer.id == activeMember?.id ? "Taken" : claimer.displayName)
                                .themeFont(.microTag, in: theme)
                                .lineLimit(1)
                        } else {
                            Image(systemName: "hand.raised.fill")
                                .font(.system(size: 9.5, weight: .bold))
                            Text("I'll Take It")
                                .themeFont(.microTag, in: theme)
                                .lineLimit(1)
                        }
                    }
                    .foregroundStyle(claimedMember != nil ? theme.onAccentSecondary : theme.accentSecondary)
                    .padding(.horizontal, 8.5)
                    .frame(height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 5 : 99, style: .continuous)
                            .fill(claimedMember != nil ? theme.accentSecondary : theme.accentSecondary.opacity(theme.isDark ? 0.16 : 0.12))
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 5 : 99, style: .continuous)
                            .strokeBorder(theme.accentSecondary.opacity(0.45), lineWidth: 0.8)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .fixedSize()
                .accessibilityLabel(claimedMember != nil ? "Release claim on \(task.title)" : "Mark \(task.title) I'll take it")
            }

            Button {
                let mins = task.sprintDurationMinutes
                session.startBeatTheClockSprint(for: task, minutes: mins)
                session.presentingSprintSheetForTask = task
            } label: {
                HStack(spacing: 3.5) {
                    Image(systemName: "timer")
                        .font(.system(size: 10, weight: .bold))
                    Text("\(task.sprintDurationMinutes)m")
                        .themeFont(.microTag, in: theme)
                }
                .foregroundStyle(theme.primaryInk)
                .padding(.horizontal, 8.5)
                .frame(height: 28)
                .background(
                    RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 5 : 99, style: .continuous)
                        .fill(theme.canvasSecondary)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 5 : 99, style: .continuous)
                        .strokeBorder(theme.borderInk.opacity(0.7), lineWidth: 0.8)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .fixedSize()
            .accessibilityLabel("Start \(task.sprintDurationMinutes) minute focus timer")

            Menu {
                choreContextMenuItems
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(theme.secondaryInk)
                    .frame(width: 32, height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 5 : 99, style: .continuous)
                            .fill(theme.canvasSecondary.opacity(0.65))
                    )
                    .frame(minWidth: 38, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .fixedSize()
            .accessibilityLabel("More actions for \(task.title)")
        }
        .fixedSize()
    }

    @ViewBuilder
    private var choreContextMenuItems: some View {
        if canClaimForTaking {
            if let claimer = claimedMember {
                Button {
                    HapticsEngine.shared.playMechanicalTap()
                    _ = try? TaskActionService.releaseTaskClaim(taskID: task.id, in: modelContext)
                    HouseholdCloudSyncService.shared.pushChangesIfConnected(in: modelContext)
                } label: {
                    Label("Release Back to 'Up for Grabs' (Taken by \(claimer.displayName))", systemImage: "arrow.uturn.backward.circle")
                }
            }

            if members.count > 1 {
                ForEach(members) { member in
                    if claimedMember?.id != member.id {
                        Button {
                            HapticsEngine.shared.playMechanicalTap()
                            _ = try? TaskActionService.claimTaskForTaking(
                                taskID: task.id,
                                byMemberID: member.id,
                                in: modelContext
                            )
                            HouseholdCloudSyncService.shared.pushChangesIfConnected(in: modelContext)
                        } label: {
                            Label("I'll Take It — \(member.emoji) \(member.displayName)", systemImage: "hand.raised.fill")
                        }
                    }
                }
            } else if claimedMember == nil {
                Button {
                    HapticsEngine.shared.playMechanicalTap()
                    _ = try? TaskActionService.claimTaskForTaking(
                        taskID: task.id,
                        byMemberID: activeMember?.id,
                        in: modelContext
                    )
                    HouseholdCloudSyncService.shared.pushChangesIfConnected(in: modelContext)
                } label: {
                    Label("Mark 'I'll Take It' for This Week", systemImage: "hand.raised.fill")
                }
            }
            Divider()
        }

        if snapshot.isActionableToday {
            Button {
                session.triggerPartialCompletionWithToast(task: task, in: modelContext)
            } label: {
                Label("Did Some (Partial Credit · 50% Battery)", systemImage: "battery.50percent")
            }

            Button {
                HapticsEngine.shared.playMechanicalTap()
                try? TaskActionService.pauseReminders(scope: .singleTask(task.id), durationMinutes: 60, in: modelContext)
            } label: {
                Label("Pause Reminders for 1 Hour", systemImage: "pause.circle")
            }

            Button {
                session.deferringTask = task
            } label: {
                Label("Snooze, Skip, or Pause…", systemImage: "sunrise")
            }
            Divider()
        }

        Button {
            let mins = task.sprintDurationMinutes
            session.startBeatTheClockSprint(for: task, minutes: mins)
            session.presentingSprintSheetForTask = task
        } label: {
            Label("Start \(task.sprintDurationMinutes)-Min Focus Timer", systemImage: "timer")
        }

        Button {
            session.editingTask = task
        } label: {
            Label("Edit Chore, Schedule & Icon…", systemImage: "pencil")
        }
    }

    private var statusAndAttributionSummary: String {
        var segments: [String] = []
        if snapshot.isActionableToday {
            segments.append(snapshot.stage.label)
        }
        segments.append(attributionAndCadenceLine)
        if (task.remindersEnabled && snapshot.isActionableToday) || snapshot.isOpenFlexiblePickup {
            segments.append(task.reminderIntervalSummary)
        }
        return segments.joined(separator: " · ")
    }

    private var attributionAndCadenceLine: String {
        if let who = lastCompletedMember, let lastDone = task.lastCompletedAt, !snapshot.isOpenFlexiblePickup {
            let days = max(0, Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: lastDone), to: Calendar.current.startOfDay(for: .now)).day ?? 0)
            let when = days == 0 ? "today" : (days == 1 ? "yesterday" : "\(days)d ago")
            let modePhrase: String = {
                if task.scheduleMode == .flexibleWhenAble {
                    return "when able"
                }
                guard task.scheduleMode == .rollingFromLastDone else { return "specific days" }
                if task.intervalCount == 1 && task.intervalUnit == .days { return "daily" }
                if (task.intervalCount == 7 && task.intervalUnit == .days) || (task.intervalCount == 1 && task.intervalUnit == .weeks) {
                    return "weekly"
                }
                let unitWord = task.intervalCount == 1 ? task.intervalUnit.singularLabel : task.intervalUnit.pluralLabel
                return "every \(task.intervalCount) \(unitWord)"
            }()
            return "\(who.emoji) \(who.displayName) did \(when) · \(modePhrase)"
        }
        return snapshot.cadenceSummary
    }

    private var turnBadgeText: String? {
        if let claimer = claimedMember {
            if claimer.id == activeMember?.id && members.count <= 1 {
                return "Taken for this week"
            }
            return "Taken by \(claimer.emoji) \(claimer.displayName)"
        }
        guard members.count > 1 else { return nil }
        switch task.assignmentMode {
        case .anyone:
            return snapshot.isOpenFlexiblePickup ? "Up for grabs" : nil
        case .assigned:
            guard let owner = responsibleMember else { return nil }
            return "\(owner.emoji) \(owner.displayName)"
        case .alternating:
            guard let owner = responsibleMember else { return "Take turns" }
            if owner.id == activeMember?.id {
                return "\(owner.emoji) Your turn"
            }
            return "\(owner.emoji) \(owner.displayName)'s turn"
        }
    }
}
