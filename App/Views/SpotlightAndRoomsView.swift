import SwiftUI
import ADHOUSEDCore

struct SpotlightAndRoomsView: View {
    @Environment(\.adhousedTheme) private var theme
    @Bindable var session: AppSessionViewModel

    let snapshot: DashboardSnapshot
    let members: [HouseholdMember]
    let activeMember: HouseholdMember?
    var isQuietMode: Bool = false

    @State private var showAlsoDueDrawer: Bool = false
    @State private var showPartnerSection: Bool = false
    @State private var showUpcomingDrawer: Bool = false

    private var dueTodayPrimary: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)] {
        snapshot.dueTodayPrimary
    }

    private var alsoDueQuietlyToday: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)] {
        snapshot.alsoDueQuietlyToday
    }

    private var dueForPartnerToday: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)] {
        snapshot.dueForPartnerToday
    }

    private var openWhenAbleItems: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)] {
        snapshot.openWhenAbleItems
    }

    private var notDueYetItems: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)] {
        snapshot.notDueYetItems
    }

    private var cardStyle: ChoreCardDisplayStyle {
        isQuietMode ? .quietMinimalRow : .spotlightCard
    }

    var body: some View {
        VStack(alignment: .leading, spacing: isQuietMode ? 14 : 18) {
            dueTodaySection

            if !alsoDueQuietlyToday.isEmpty {
                alsoDueQuietlySection
            }

            if !openWhenAbleItems.isEmpty {
                whenAblePickupSection
            }

            if !dueForPartnerToday.isEmpty {
                partnerDueSection
            }

            if !notDueYetItems.isEmpty {
                notDueYetSection
            }
        }
    }

    // MARK: - 1. Due Today / Today's Plan Section

    private var dueTodaySection: some View {
        let cap = session.selectedRoom != nil ? 12 : (isQuietMode ? 5 : 4)
        let visibleDeck = session.showAllDueTasksInSpotlight
            ? dueTodayPrimary
            : Array(dueTodayPrimary.prefix(cap))
        let hiddenCount = max(0, dueTodayPrimary.count - cap)

        let sectionTitle: String = {
            if let room = session.selectedRoom {
                return "\(room.title) — Due Today"
            }
            if snapshot.activeCapacity != nil {
                return "Today's Plan"
            }
            return isQuietMode ? "Focus Today" : "Due Today"
        }()

        let badgeColor = dueTodayPrimary.isEmpty ? theme.freshColor : theme.dueNowColor
        let badgeLabel: String = {
            if dueTodayPrimary.isEmpty {
                return theme.isTerminalHUD ? "ALL DONE" : "All done"
            }
            if let cap = snapshot.activeCapacity {
                let mins = dueTodayPrimary.reduce(0) { $0 + $1.task.estimatedMinutes }
                if let limit = cap.minutesAvailable {
                    return theme.isTerminalHUD ? "\(dueTodayPrimary.count) · ~\(mins)/\(limit)M" : "\(dueTodayPrimary.count) · ~\(mins)m"
                }
                return theme.isTerminalHUD ? "\(dueTodayPrimary.count) IN PLAN" : "\(dueTodayPrimary.count) in plan"
            }
            return theme.isTerminalHUD ? "\(dueTodayPrimary.count) DUE" : "\(dueTodayPrimary.count) due"
        }()

        return VStack(alignment: .leading, spacing: 11) {
            DimensionalSectionHeader(title: sectionTitle, accentTint: badgeColor) {
                Text(badgeLabel)
                    .themeFont(.microTag, in: theme)
                    .foregroundStyle(badgeColor)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 5 : 99, style: .continuous)
                            .fill(badgeColor.opacity(theme.isDark ? 0.17 : 0.12))
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 5 : 99, style: .continuous)
                            .strokeBorder(badgeColor.opacity(0.32), lineWidth: 0.9)
                    }
                    .fixedSize(horizontal: true, vertical: false)
            }

            if visibleDeck.isEmpty {
                calmCaughtUpCard
            } else {
                VStack(spacing: isQuietMode ? 9 : 11) {
                    ForEach(visibleDeck, id: \.task.id) { pair in
                        ChoreTaskCardView(
                            session: session,
                            task: pair.task,
                            snapshot: pair.snapshot,
                            members: members,
                            activeMember: activeMember,
                            displayStyle: cardStyle,
                            learnedInsight: snapshot.learnedDurationsByTaskID[pair.task.id],
                            cadenceSuggestion: snapshot.cadenceSuggestionsByTaskID[pair.task.id]
                        )
                    }
                }

                if hiddenCount > 0 {
                    Button {
                        HapticsEngine.shared.playMechanicalTap()
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                            session.showAllDueTasksInSpotlight.toggle()
                        }
                    } label: {
                        HStack {
                            Image(systemName: session.showAllDueTasksInSpotlight ? "chevron.up.circle.fill" : "plus.circle.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(theme.accentPrimary)
                            Text(
                                session.showAllDueTasksInSpotlight
                                    ? "Show top \(cap) focus chores only"
                                    : "Show \(hiddenCount) more due today"
                            )
                            .themeFont(.captionStrong, in: theme)
                            Spacer()
                        }
                        .foregroundStyle(theme.primaryInk)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .adhousedCard(compact: true)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var calmCaughtUpCard: some View {
        let activeBreak = ADHOUSEDPreferences.shared.activeVacationBreak()
        let tint = activeBreak != nil ? theme.warmingColor : theme.freshColor
        let isFiltered = session.selectedRoom != nil || session.lowSpoonsFilterEnabled

        return VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 13) {
                ChoreIconBadgeView(
                    iconSymbol: activeBreak?.iconSymbol ?? "omarchy:spark",
                    tint: tint,
                    size: 42
                )
                VStack(alignment: .leading, spacing: 3) {
                    SalientText(
                        activeBreak != nil
                            ? "Paused for \(activeBreak!.title)"
                            : (session.selectedRoom != nil
                                ? "Nothing due in \(session.selectedRoom!.title) right now!"
                                : (session.lowSpoonsFilterEnabled
                                    ? "No quick ≤5m chores due right now!"
                                    : "You're all caught up for today!")),
                        style: .subheadlineStrong,
                        color: theme.primaryInk
                    )
                    Text(
                        activeBreak != nil
                            ? "Chores and alerts resume \(activeBreak!.endDate.formatted(date: .abbreviated, time: .shortened))."
                            : (isFiltered
                                ? "All chores matching this filter are already taken care of."
                                : "Everything on your list for today is complete.")
                    )
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            if isFiltered {
                Button {
                    HapticsEngine.shared.playMechanicalTap()
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                        session.selectedRoom = nil
                        session.lowSpoonsFilterEnabled = false
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 11, weight: .bold))
                        Text("Show All Rooms & Chores")
                            .themeFont(.pillLabel, in: theme)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                }
                .buttonStyle(TactileActionButtonStyle(fill: theme.cardElevatedSurface, foreground: theme.primaryInk))
            }
        }
        .padding(15)
        .adhousedCard(highlightTint: tint, leadingStripe: tint)
    }

    // MARK: - 1A. Also Due · Silenced for Today (When Check-In Plan Is Active)

    private var alsoDueQuietlySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                HapticsEngine.shared.playMechanicalTap()
                withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
                    showAlsoDueDrawer.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "moon.zzz.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.secondaryInk)
                    Text("Also Due · No Pressure Today (\(alsoDueQuietlyToday.count))")
                        .themeFont(.subheadlineStrong, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Image(systemName: showAlsoDueDrawer ? "chevron.up" : "chevron.down")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(theme.secondaryInk)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .adhousedCard(compact: true)
            }
            .buttonStyle(.plain)

            if showAlsoDueDrawer {
                VStack(spacing: isQuietMode ? 9 : 11) {
                    ForEach(alsoDueQuietlyToday, id: \.task.id) { pair in
                        ChoreTaskCardView(
                            session: session,
                            task: pair.task,
                            snapshot: pair.snapshot,
                            members: members,
                            activeMember: activeMember,
                            displayStyle: cardStyle
                        )
                    }
                }
            }
        }
    }

    // MARK: - 1B. Pick Up When Able · Up for Grabs Section

    private var whenAblePickupSection: some View {
        let count = openWhenAbleItems.count
        let badgeLabel = theme.isTerminalHUD ? "\(count) OPEN" : "\(count) open"

        return VStack(alignment: .leading, spacing: 10) {
            DimensionalSectionHeader(title: "Pick Up When Able", accentTint: theme.accentSecondary) {
                Text(badgeLabel)
                    .themeFont(.microTag, in: theme)
                    .foregroundStyle(theme.accentSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 5 : 99, style: .continuous)
                            .fill(theme.accentSecondary.opacity(theme.isDark ? 0.17 : 0.12))
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 5 : 99, style: .continuous)
                            .strokeBorder(theme.accentSecondary.opacity(0.32), lineWidth: 0.9)
                    }
                    .fixedSize(horizontal: true, vertical: false)
            }

            if !isQuietMode {
                Text("Open this cycle with zero deadline pressure — tap 'I'll Take It' to claim one for the week or 'Done' when finished.")
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                    .padding(.horizontal, 2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: isQuietMode ? 9 : 11) {
                ForEach(openWhenAbleItems, id: \.task.id) { pair in
                    ChoreTaskCardView(
                        session: session,
                        task: pair.task,
                        snapshot: pair.snapshot,
                        members: members,
                        activeMember: activeMember,
                        displayStyle: cardStyle
                    )
                }
            }
        }
    }

    // MARK: - 2. Partner's Turn Section

    private var partnerDueSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                HapticsEngine.shared.playMechanicalTap()
                withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
                    showPartnerSection.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "person.2.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.accentSecondary)
                    Text("Assigned to Partner (\(dueForPartnerToday.count) due)")
                        .themeFont(.subheadlineStrong, in: theme)
                        .foregroundStyle(theme.primaryInk)
                    Spacer()
                    Image(systemName: showPartnerSection ? "chevron.up" : "chevron.down")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(theme.secondaryInk)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .adhousedCard(compact: true)
            }
            .buttonStyle(.plain)

            if showPartnerSection {
                VStack(spacing: isQuietMode ? 9 : 11) {
                    ForEach(dueForPartnerToday, id: \.task.id) { pair in
                        ChoreTaskCardView(
                            session: session,
                            task: pair.task,
                            snapshot: pair.snapshot,
                            members: members,
                            activeMember: activeMember,
                            displayStyle: cardStyle
                        )
                    }
                }
            }
        }
    }

    // MARK: - 3. Not Due Yet Section

    private var notDueYetSection: some View {
        let autoExpand = session.selectedRoom != nil
        let isExpanded = autoExpand || showUpcomingDrawer

        return VStack(alignment: .leading, spacing: 10) {
            if autoExpand {
                DimensionalSectionHeader(
                    title: "Not Due Yet in \(session.selectedRoom!.title)",
                    accentTint: theme.freshColor
                ) {
                    Text("\(notDueYetItems.count) clean")
                        .themeFont(.microTag, in: theme)
                        .foregroundStyle(theme.freshColor)
                }
                .padding(.top, 2)
            } else {
                Button {
                    HapticsEngine.shared.playMechanicalTap()
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
                        showUpcomingDrawer.toggle()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(theme.freshColor)
                        Text("Not Due Yet · Already Clean (\(notDueYetItems.count))")
                            .themeFont(.subheadlineStrong, in: theme)
                            .foregroundStyle(theme.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer()
                        Image(systemName: showUpcomingDrawer ? "chevron.up" : "chevron.down")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(theme.secondaryInk)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .adhousedCard(compact: true)
                }
                .buttonStyle(.plain)
            }

            if isExpanded {
                VStack(spacing: isQuietMode ? 9 : 10) {
                    ForEach(notDueYetItems, id: \.task.id) { pair in
                        ChoreTaskCardView(
                            session: session,
                            task: pair.task,
                            snapshot: pair.snapshot,
                            members: members,
                            activeMember: activeMember,
                            displayStyle: cardStyle
                        )
                    }
                }
            }
        }
    }
}
