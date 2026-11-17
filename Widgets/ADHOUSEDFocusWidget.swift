import WidgetKit
import SwiftUI
import SwiftData
import AppIntents
import ADHOUSEDCore

struct WidgetChoreRowItem: Identifiable, Sendable {
    let id: String
    let title: String
    let iconSymbol: String
    let room: RoomCategory
    let estimatedMinutes: Int
    let batteryFill: Double
    let stage: FreshnessStage
    let cadenceSummary: String
    let turnBadge: String?
    let isInUndoGraceState: Bool
    let isCompletedOrUpcoming: Bool
}

struct ADHOUSEDFocusTimelineEntry: TimelineEntry {
    let date: Date
    let headerLabel: String
    let items: [WidgetChoreRowItem]
    let totalDueCount: Int
    let themePreset: ThemePreset
    let colorSchemePreference: ColorSchemePreference
    let colorOverrides: ThemeColorOverrides
    let bionicReadingEnabled: Bool
}

struct ADHOUSEDFocusProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> ADHOUSEDFocusTimelineEntry {
        sampleEntry(at: .now)
    }

    func snapshot(for configuration: ADHOUSEDWidgetConfigIntent, in context: Context) async -> ADHOUSEDFocusTimelineEntry {
        await buildSnapshotEntry(for: configuration, isPreview: context.isPreview)
    }

    func timeline(for configuration: ADHOUSEDWidgetConfigIntent, in context: Context) async -> Timeline<ADHOUSEDFocusTimelineEntry> {
        await buildTimelineEntries(for: configuration, at: Date())
    }

    @MainActor
    private func buildSnapshotEntry(
        for configuration: ADHOUSEDWidgetConfigIntent,
        isPreview: Bool
    ) -> ADHOUSEDFocusTimelineEntry {
        let container = try? SharedAppGroup.makeModelContainer()
        return withExtendedLifetime(container) {
            let entry = buildEntryWithExpiry(for: configuration, at: .now, container: container).entry
            if isPreview && entry.items.isEmpty {
                return sampleEntry(
                    at: .now,
                    themePreset: entry.themePreset,
                    colorSchemePreference: entry.colorSchemePreference,
                    colorOverrides: entry.colorOverrides,
                    bionicReadingEnabled: entry.bionicReadingEnabled
                )
            }
            return entry
        }
    }

    @MainActor
    private func buildTimelineEntries(
        for configuration: ADHOUSEDWidgetConfigIntent,
        at now: Date
    ) -> Timeline<ADHOUSEDFocusTimelineEntry> {
        let container = try? SharedAppGroup.makeModelContainer()
        return withExtendedLifetime(container) {
            let (currentEntry, earliestUndoExpiry, nextBreakTransition) = buildEntryWithExpiry(
                for: configuration,
                at: now,
                container: container
            )

            var entries: [ADHOUSEDFocusTimelineEntry] = [currentEntry]
            if let expiry = earliestUndoExpiry, expiry > now {
                let postGraceDate = expiry.addingTimeInterval(0.4)
                let (rotatedEntry, _, _) = buildEntryWithExpiry(
                    for: configuration,
                    at: postGraceDate,
                    container: container
                )
                entries.append(rotatedEntry)
            }

            var nextRefresh = Calendar.current.date(byAdding: .minute, value: 20, to: now) ?? now.addingTimeInterval(1200)
            if let breakTransition = nextBreakTransition, breakTransition > now, breakTransition < nextRefresh {
                nextRefresh = breakTransition.addingTimeInterval(1.0)
            }
            return Timeline(entries: entries, policy: .after(nextRefresh))
        }
    }

    @MainActor
    private func buildEntryWithExpiry(
        for configuration: ADHOUSEDWidgetConfigIntent,
        at referenceDate: Date,
        container: ModelContainer?
    ) -> (entry: ADHOUSEDFocusTimelineEntry, earliestUndoExpiry: Date?, nextBreakTransition: Date?) {
        let prefs = ADHOUSEDPreferences.shared
        prefs.reloadFromSharedDefaults()
        let currentOverrides = prefs.colorOverrides(for: prefs.themePreset)

        guard let container else {
            return (sampleEntry(at: referenceDate), nil, nil)
        }
        let context = container.mainContext
        let allTasks = ((try? context.fetch(FetchDescriptor<ChoreTask>())) ?? []).filter { !$0.isArchived }
        let members = (try? context.fetch(FetchDescriptor<HouseholdMember>())) ?? []
        let membersByID = Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0) })
        let activeMemberID = configuration.onlyMyActionableTasks ? prefs.activeMemberID : nil

        let activeBreak = prefs.activeVacationBreak(at: referenceDate)
        let nextBreakTransition: Date? = {
            if let activeBreak {
                return activeBreak.endDate
            }
            return prefs.nextUpcomingVacationBreak(at: referenceDate)?.startDate
        }()

        if allTasks.isEmpty {
            return (
                ADHOUSEDFocusTimelineEntry(
                    date: referenceDate,
                    headerLabel: activeBreak.map { "⏸ \($0.title.uppercased())" } ?? "ADHOUSED",
                    items: [],
                    totalDueCount: 0,
                    themePreset: prefs.themePreset,
                    colorSchemePreference: prefs.colorSchemePreference,
                    colorOverrides: currentOverrides,
                    bionicReadingEnabled: prefs.bionicReadingEnabled
                ),
                nil,
                nextBreakTransition
            )
        }

        let candidateTasks: [ChoreTask]
        let header: String

        switch configuration.displayMode {
        case .topDueQueue:
            header = "DUE TODAY"
            candidateTasks = allTasks.filter {
                !configuration.onlyMyActionableTasks || $0.isActionable(forMemberID: activeMemberID, at: referenceDate) || $0.hasActiveUndoGraceWindow(at: referenceDate)
            }
        case .lowSpoonsQuickWins:
            header = "QUICK & EASY (≤5M)"
            candidateTasks = allTasks.filter {
                $0.isQuickLowSpoonWin && (!configuration.onlyMyActionableTasks || $0.isActionable(forMemberID: activeMemberID, at: referenceDate) || $0.hasActiveUndoGraceWindow(at: referenceDate))
            }
        case .roomFilter:
            let room = configuration.roomFilter.roomCategory
            header = room.title.uppercased()
            candidateTasks = allTasks.filter {
                $0.room == room && (!configuration.onlyMyActionableTasks || $0.isActionable(forMemberID: activeMemberID, at: referenceDate) || $0.hasActiveUndoGraceWindow(at: referenceDate))
            }
        case .pinnedChore:
            header = "PINNED CHORE"
            if let pinnedID = configuration.pinnedChore?.id {
                candidateTasks = allTasks.filter { $0.id.uuidString == pinnedID }
            } else {
                candidateTasks = Array(allTasks.prefix(1))
            }
        }

        let sorted = FreshnessCalculator.sortedByUrgency(
            tasks: candidateTasks,
            forMemberID: activeMemberID,
            now: referenceDate
        )

        let rawDueOnly = sorted.filter { $0.snapshot.isActionableToday || $0.task.hasActiveUndoGraceWindow(at: referenceDate) }
        let dueOnly: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)]
        let activeCapacity = configuration.displayMode == .topDueQueue ? prefs.activeDailyCapacity(at: referenceDate) : nil
        if let activeCapacity, !rawDueOnly.isEmpty {
            let plan = DayPlanner.buildTodayPlan(
                from: rawDueOnly,
                capacity: activeCapacity,
                memberID: activeMemberID,
                now: referenceDate
            )
            let planIDs = plan.planIDSet
            dueOnly = rawDueOnly.filter { $0.task.hasActiveUndoGraceWindow(at: referenceDate) || planIDs.contains($0.task.id) }
        } else {
            dueOnly = rawDueOnly
        }
        let actionableDueCount = dueOnly.filter { !$0.task.hasActiveUndoGraceWindow(at: referenceDate) }.count
        let openFlexible = sorted.filter { $0.snapshot.isOpenFlexiblePickup && !$0.task.hasActiveUndoGraceWindow(at: referenceDate) }
        let dueAndFlexible = dueOnly + openFlexible

        let showingPinnedDone = dueAndFlexible.isEmpty && configuration.displayMode == .pinnedChore
        let chosenSource: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)]
        if !dueAndFlexible.isEmpty {
            chosenSource = Array(dueAndFlexible.prefix(5))
        } else if showingPinnedDone {
            chosenSource = Array(sorted.prefix(1))
        } else {
            chosenSource = []
        }

        let earliestUndoExpiry = chosenSource
            .compactMap { $0.task.hasActiveUndoGraceWindow(at: referenceDate) ? $0.task.pendingUndoExpiresAt : nil }
            .min()

        let effectiveHeader: String = {
            if let activeBreak {
                return "⏸ \(activeBreak.title.uppercased())"
            }
            if dueOnly.isEmpty && !openFlexible.isEmpty && configuration.displayMode == .topDueQueue {
                return "WHEN ABLE · UP FOR GRABS"
            }
            if activeCapacity != nil && configuration.displayMode == .topDueQueue {
                return "TODAY'S PLAN"
            }
            return header
        }()

        let items: [WidgetChoreRowItem] = chosenSource.map { pair in
            let task = pair.task
            let snap = pair.snapshot
            let inUndoGrace = task.hasActiveUndoGraceWindow(at: referenceDate)
            let completedOrUpcoming = showingPinnedDone && !inUndoGrace && !snap.isActionableToday && !snap.isOpenFlexiblePickup
            let turnText: String? = {
                if let claimedID = task.activeClaimedByMemberID(at: referenceDate),
                   let claimer = membersByID[claimedID] {
                    return "Taken by \(claimer.emoji) \(claimer.displayName)"
                }
                if members.count > 1, let ownerID = task.responsibleMemberID(at: referenceDate), let owner = membersByID[ownerID] {
                    return "\(owner.emoji) \(owner.displayName)"
                }
                if snap.isOpenFlexiblePickup {
                    return "Up for Grabs"
                }
                return nil
            }()

            return WidgetChoreRowItem(
                id: task.id.uuidString,
                title: task.title,
                iconSymbol: task.iconSymbol,
                room: task.room,
                estimatedMinutes: task.estimatedMinutes,
                batteryFill: snap.batteryFill,
                stage: snap.stage,
                cadenceSummary: snap.cadenceSummary,
                turnBadge: turnText,
                isInUndoGraceState: inUndoGrace,
                isCompletedOrUpcoming: completedOrUpcoming
            )
        }

        return (
            ADHOUSEDFocusTimelineEntry(
                date: referenceDate,
                headerLabel: effectiveHeader,
                items: items,
                totalDueCount: actionableDueCount,
                themePreset: prefs.themePreset,
                colorSchemePreference: prefs.colorSchemePreference,
                colorOverrides: currentOverrides,
                bionicReadingEnabled: prefs.bionicReadingEnabled
            ),
            earliestUndoExpiry,
            nextBreakTransition
        )
    }

    private func sampleEntry(
        at date: Date,
        themePreset: ThemePreset = .quietSanctuary,
        colorSchemePreference: ColorSchemePreference = .signature,
        colorOverrides: ThemeColorOverrides = ThemeColorOverrides(),
        bionicReadingEnabled: Bool = false
    ) -> ADHOUSEDFocusTimelineEntry {
        ADHOUSEDFocusTimelineEntry(
            date: date,
            headerLabel: "DUE TODAY",
            items: [
                WidgetChoreRowItem(
                    id: UUID().uuidString,
                    title: "Unload dishwasher",
                    iconSymbol: "dishwasher.fill",
                    room: .kitchen,
                    estimatedMinutes: 5,
                    batteryFill: 0.08,
                    stage: .dueToday,
                    cadenceSummary: "Done yesterday · daily",
                    turnBadge: "🦊 Me",
                    isInUndoGraceState: false,
                    isCompletedOrUpcoming: false
                ),
                WidgetChoreRowItem(
                    id: UUID().uuidString,
                    title: "Scoop litter box",
                    iconSymbol: "pawprint.fill",
                    room: .petsAndPlants,
                    estimatedMinutes: 3,
                    batteryFill: 0.05,
                    stage: .needsAttentionNow,
                    cadenceSummary: "Done 2d ago · daily",
                    turnBadge: nil,
                    isInUndoGraceState: false,
                    isCompletedOrUpcoming: false
                )
            ],
            totalDueCount: 2,
            themePreset: themePreset,
            colorSchemePreference: colorSchemePreference,
            colorOverrides: colorOverrides,
            bionicReadingEnabled: bionicReadingEnabled
        )
    }
}

struct ADHOUSEDFocusWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    let entry: ADHOUSEDFocusTimelineEntry

    private var theme: ADHOUSEDThemeTokens {
        let effective = ADHOUSEDThemeTokens.effectiveColorScheme(
            preset: entry.themePreset,
            preference: entry.colorSchemePreference,
            systemColorScheme: colorScheme
        )
        return ADHOUSEDThemeTokens.resolve(
            preset: entry.themePreset,
            colorScheme: effective,
            overrides: entry.colorOverrides
        )
    }

    var body: some View {
        let _ = ADHOUSEDFontRegistry.registerFontsIfNeeded()
        Group {
            switch family {
            case .systemSmall:
                smallHomeWidget
            case .systemMedium:
                listHomeWidget(maxRows: 2)
            case .systemLarge:
                listHomeWidget(maxRows: 4)
            case .accessoryRectangular:
                lockScreenRectangularWidget
            case .accessoryCircular:
                lockScreenCircularWidget
            default:
                listHomeWidget(maxRows: 2)
            }
        }
        .fontDesign(theme.fontDesign)
        .environment(\.adhousedTheme, theme)
        .containerBackground(for: .widget) {
            theme.canvasBackground
        }
    }

    // MARK: - Home Screen Small (1-Tap Single Hero Chore + Inline Undo)

    private var smallHomeWidget: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(theme.hudTag(entry.headerLabel))
                    .font(.system(size: 9, weight: .black, design: theme.fontDesign))
                    .tracking(0.6)
                    .foregroundStyle(theme.secondaryInk)
                    .lineLimit(1)
                Spacer()
                if entry.totalDueCount > 0 {
                    Text("\(entry.totalDueCount)")
                        .font(.system(size: 10, weight: .black, design: theme.fontDesign))
                        .foregroundStyle(theme.onDueNow)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 4 : 99, style: .continuous)
                                .fill(theme.dueNowColor)
                        )
                }
            }

            if let top = entry.items.first {
                if top.isInUndoGraceState {
                    Button(intent: UndoCompleteTaskIntent(taskIDString: top.id)) {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Done!", systemImage: "checkmark.seal.fill")
                                .themeFont(.chip, in: theme)
                                .foregroundStyle(theme.freshColor)
                            Text(top.title)
                                .themeFont(.caption, in: theme)
                                .foregroundStyle(theme.secondaryInk)
                                .lineLimit(2)
                            Spacer(minLength: 2)
                            HStack {
                                Image(systemName: "arrow.uturn.backward")
                                Text("Undo")
                            }
                            .themeFont(.chip, in: theme)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: theme.pillCornerRadius, style: .continuous)
                                    .fill(theme.warmingColor)
                            )
                            .foregroundStyle(theme.onWarming)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } else if top.isCompletedOrUpcoming {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            ChoreIconBadgeView(
                                iconSymbol: top.iconSymbol,
                                tint: theme.freshColor,
                                size: 22
                            )
                            Label("Done for today", systemImage: "checkmark.seal.fill")
                                .font(.system(size: 10, weight: .bold, design: theme.fontDesign))
                                .foregroundStyle(theme.freshColor)
                                .lineLimit(1)
                        }

                        SalientText(
                            top.title,
                            bionicEnabled: entry.bionicReadingEnabled,
                            font: .subheadline.weight(.heavy),
                            color: theme.primaryInk,
                            lineLimit: 2
                        )

                        Spacer(minLength: 2)

                        Text(top.cadenceSummary)
                            .themeFont(.caption, in: theme)
                            .foregroundStyle(theme.secondaryInk)
                            .lineLimit(2)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                } else {
                    Button(intent: CompleteTaskIntent(taskIDString: top.id, fromWidgetUndoable: true)) {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 6) {
                                ChoreIconBadgeView(
                                    iconSymbol: top.iconSymbol,
                                    tint: theme.roomAccent(for: top.room),
                                    size: 22
                                )
                                Text("~\(top.estimatedMinutes) min")
                                    .font(.system(size: 10, weight: .bold, design: theme.fontDesign))
                                    .foregroundStyle(theme.secondaryInk)
                            }

                            SalientText(
                                top.title,
                                bionicEnabled: entry.bionicReadingEnabled,
                                font: .subheadline.weight(.heavy),
                                color: theme.primaryInk,
                                lineLimit: 2
                            )

                            Spacer(minLength: 2)

                            HStack(spacing: 5) {
                                Image(systemName: "checkmark.circle.fill")
                                Text("Mark Done")
                            }
                            .themeFont(.chip, in: theme)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: theme.pillCornerRadius, style: .continuous)
                                    .fill(theme.accentPrimary)
                            )
                            .foregroundStyle(theme.onAccentPrimary)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Spacer()
                Image(systemName: "checkmark.seal.fill")
                    .font(.title2)
                    .foregroundStyle(theme.freshColor)
                Text("All Caught Up!")
                    .themeFont(.bodyStrong, in: theme)
                    .foregroundStyle(theme.primaryInk)
                Text("No chores due right now")
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                Spacer()
            }
        }
    }

    // MARK: - Home Screen Medium & Large (Multi-Row 1-Tap Queue + Inline Undo)

    private func listHomeWidget(maxRows: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                HStack(spacing: 5) {
                    Image(systemName: theme.isTerminalHUD ? "terminal.fill" : "sparkles")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(theme.accentPrimary)
                    Text(theme.hudTag(entry.headerLabel))
                        .font(.system(size: 10, weight: .black, design: theme.fontDesign))
                        .tracking(0.7)
                        .foregroundStyle(theme.secondaryInk)
                        .lineLimit(1)
                }
                Spacer()
                Text(entry.totalDueCount == 0 ? "All Caught Up" : "\(entry.totalDueCount) Due")
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(entry.totalDueCount == 0 ? theme.freshColor : theme.dueNowColor)
            }

            if entry.items.isEmpty {
                Spacer()
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.title)
                        .foregroundStyle(theme.freshColor)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("All Chores Caught Up!")
                            .themeFont(.bodyStrong, in: theme)
                            .foregroundStyle(theme.primaryInk)
                        Text("Nothing due right now.")
                            .themeFont(.caption, in: theme)
                            .foregroundStyle(theme.secondaryInk)
                    }
                    Spacer()
                }
                Spacer()
            } else {
                VStack(spacing: 7) {
                    ForEach(entry.items.prefix(maxRows)) { item in
                        widgetInteractiveRow(item)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    @ViewBuilder
    private func widgetInteractiveRow(_ item: WidgetChoreRowItem) -> some View {
        if item.isInUndoGraceState {
            Button(intent: UndoCompleteTaskIntent(taskIDString: item.id)) {
                widgetInteractiveRowSurface(item)
            }
            .buttonStyle(.plain)
        } else if item.isCompletedOrUpcoming {
            widgetInteractiveRowSurface(item)
        } else {
            Button(intent: CompleteTaskIntent(taskIDString: item.id, fromWidgetUndoable: true)) {
                widgetInteractiveRowSurface(item)
            }
            .buttonStyle(.plain)
        }
    }

    private func widgetInteractiveRowSurface(_ item: WidgetChoreRowItem) -> some View {
        HStack(spacing: 10) {
            if item.isInUndoGraceState {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(theme.freshColor)
                    .font(.headline)
                Text("Done: \(item.title)")
                    .themeFont(.chip, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                    .lineLimit(1)
                Spacer()
                Text("Undo")
                    .themeFont(.caption, in: theme)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: theme.pillCornerRadius, style: .continuous)
                            .fill(theme.warmingColor)
                    )
                    .foregroundStyle(theme.onWarming)
            } else if item.isCompletedOrUpcoming {
                ChoreIconBadgeView(
                    iconSymbol: item.iconSymbol,
                    tint: theme.freshColor,
                    size: 28
                )

                VStack(alignment: .leading, spacing: 2) {
                    SalientText(
                        item.title,
                        bionicEnabled: entry.bionicReadingEnabled,
                        font: .caption.weight(.heavy),
                        color: theme.primaryInk,
                        lineLimit: 1
                    )
                    Text(item.cadenceSummary)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(theme.secondaryInk)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Label("Done", systemImage: "checkmark.seal.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(theme.freshColor)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: theme.pillCornerRadius, style: .continuous)
                            .fill(theme.freshColor.opacity(theme.isDark ? 0.18 : 0.12))
                    )
            } else {
                ChoreIconBadgeView(
                    iconSymbol: item.iconSymbol,
                    tint: theme.roomAccent(for: item.room),
                    size: 28
                )

                VStack(alignment: .leading, spacing: 2) {
                    SalientText(
                        item.title,
                        bionicEnabled: entry.bionicReadingEnabled,
                        font: .caption.weight(.heavy),
                        color: theme.primaryInk,
                        lineLimit: 1
                    )
                    HStack(spacing: 5) {
                        Text("\(item.room.shortTitle) · ~\(item.estimatedMinutes) min")
                        if let turn = item.turnBadge {
                            Text("· \(turn)")
                        }
                    }
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(theme.secondaryInk)
                    .lineLimit(1)
                }

                Spacer(minLength: 4)

                HStack(spacing: 4) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .black))
                    Text("Done")
                        .font(.system(size: 11, weight: .heavy))
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: theme.pillCornerRadius, style: .continuous)
                        .fill(theme.accentPrimary)
                )
                .foregroundStyle(theme.onAccentPrimary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .contentShape(Rectangle())
        .background(
            RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 8 : 12, style: .continuous)
                .fill(theme.cardSurface)
        )
        .overlay {
            if theme.isTerminalHUD {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: theme.focusGradientColors,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.25
                    )
            } else {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(theme.borderInk, lineWidth: theme.usesHardOffsetShadow ? 1.8 : 0.8)
            }
        }
    }

    // MARK: - Lock Screen Accessory Rectangular & Circular

    private var lockScreenRectangularWidget: some View {
        Group {
            if let top = entry.items.first {
                if top.isInUndoGraceState {
                    Button(intent: UndoCompleteTaskIntent(taskIDString: top.id)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Label("Marked Done!", systemImage: "checkmark.circle.fill")
                                .font(.caption.weight(.heavy))
                            Text("Tap here within 8s to Undo")
                                .font(.caption2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                } else {
                    Button(intent: CompleteTaskIntent(taskIDString: top.id, fromWidgetUndoable: true)) {
                        HStack(spacing: 8) {
                            Image(systemName: "circle.inset.filled")
                                .font(.headline)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(top.title)
                                    .font(.caption.weight(.heavy))
                                    .lineLimit(2)
                                Text("Tap to complete · ~\(top.estimatedMinutes)m · \(entry.totalDueCount) due")
                                    .font(.caption2)
                                    .opacity(0.85)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                    .buttonStyle(.plain)
                }
            } else {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.seal.fill")
                    VStack(alignment: .leading, spacing: 1) {
                        Text("All Caught Up")
                            .font(.caption.weight(.bold))
                        Text("No chores due")
                            .font(.caption2)
                    }
                }
            }
        }
    }

    private var lockScreenCircularWidget: some View {
        ZStack {
            AccessoryWidgetBackground()
            if let top = entry.items.first {
                let sfSym = ChoreIconCatalog.fallbackSystemSymbol(for: top.iconSymbol)
                if top.isInUndoGraceState {
                    Button(intent: UndoCompleteTaskIntent(taskIDString: top.id)) {
                        VStack(spacing: 1) {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.caption.weight(.bold))
                            Text("UNDO")
                                .font(.system(size: 8, weight: .black))
                        }
                    }
                    .buttonStyle(.plain)
                } else {
                    Button(intent: CompleteTaskIntent(taskIDString: top.id, fromWidgetUndoable: true)) {
                        VStack(spacing: 1) {
                            Image(systemName: sfSym)
                                .font(.caption.weight(.bold))
                            Text("\(entry.totalDueCount)")
                                .font(.caption2.weight(.black))
                        }
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Image(systemName: "checkmark")
                    .font(.headline.weight(.bold))
            }
        }
    }
}

struct ADHOUSEDFocusWidget: Widget {
    let kind: String = "ADHOUSEDFocusWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: kind,
            intent: ADHOUSEDWidgetConfigIntent.self,
            provider: ADHOUSEDFocusProvider()
        ) { entry in
            ADHOUSEDFocusWidgetView(entry: entry)
        }
        .configurationDisplayName("ADHOUSED 1-Tap Chores")
        .description("Check off due household tasks in 1 tap (with an 8-second Undo safety window) right from your Home Screen or Lock Screen.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .systemLarge,
            .accessoryRectangular,
            .accessoryCircular
        ])
    }
}
