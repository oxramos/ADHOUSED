import SwiftUI
import SwiftData
import ADHOUSEDCore

struct TaskEditorSheet: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \CompletionRecord.completedAt, order: .reverse) private var completions: [CompletionRecord]

    let existingTask: ChoreTask?
    let members: [HouseholdMember]
    let householdID: UUID

    @State private var title: String = ""
    @State private var firstStep: String = ""
    @State private var microStepsText: String = ""
    @State private var showMoreOptions: Bool = false
    @State private var iconSymbol: String = "sparkles"
    @State private var room: RoomCategory = .kitchen
    @State private var scheduleMode: ScheduleMode = .rollingFromLastDone
    @State private var intervalCount: Int = 7
    @State private var intervalUnit: IntervalUnit = .days
    @State private var fixedWeekdays: Set<Int> = [3]

    @State private var energyLevel: EnergyLevel = .lowSpoons
    @State private var estimatedMinutes: Int = 5

    @State private var remindersEnabled: Bool = true
    @State private var nagIntervalMinutes: Int = 60
    @State private var intensityTier: ReminderIntensityTier = .stickyLiveActivity
    @State private var alarmCutoffHour: Int = 20
    @State private var showReminderStyleDetails: Bool = false

    @State private var assignmentMode: AssignmentMode = .anyone
    @State private var selectedOwnerID: UUID? = nil
    @State private var claimedByMemberID: UUID? = nil

    @State private var alsoSaveToCatalog: Bool = false

    @State private var isChorePausedUntilDate: Bool = false
    @State private var chorePausedUntil: Date = Date.now.addingTimeInterval(2 * 86_400)

    private let nagOptions = [15, 30, 45, 60, 120, 180]
    private let minuteOptions = [2, 5, 10, 15, 30]

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                theme.canvasBackground.ignoresSafeArea()

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        titleAndIconCard
                        recurrenceCard
                        effortAndTimeCard

                        Button {
                            HapticsEngine.shared.playMechanicalTap()
                            withAnimation(.easeInOut(duration: 0.2)) {
                                showMoreOptions.toggle()
                            }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: showMoreOptions ? "chevron.down.circle.fill" : "slider.horizontal.3")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(theme.accentPrimary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("More Options (Reminders, Sharing & Pause)")
                                        .themeFont(.subheadlineStrong, in: theme)
                                        .foregroundStyle(theme.primaryInk)
                                    Text(moreOptionsSummary)
                                        .themeFont(.caption, in: theme)
                                        .foregroundStyle(theme.secondaryInk)
                                }
                                Spacer()
                            }
                            .padding(14)
                            .adhousedCard(compact: true)
                        }
                        .buttonStyle(.plain)

                        if showMoreOptions {
                            persistentReminderCard
                            if members.count > 1 || scheduleMode == .flexibleWhenAble {
                                householdAssignmentCard
                            }
                            if existingTask == nil {
                                saveToCatalogOptionCard
                            }
                            if existingTask != nil {
                                singleChorePauseCard
                            }
                        }

                        if let existingTask {
                            archiveDeleteCard(existingTask)
                        }
                    }
                    .padding(18)
                }
                .scrollDismissesKeyboard(.interactively)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    bottomSaveBar
                }
            }
            .navigationTitle(existingTask == nil ? "New Chore" : "Edit Chore")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { saveTask() }
                        .fontWeight(.heavy)
                        .disabled(!canSave)
                }
            }
            .onAppear(perform: populateIfEditing)
        }
    }

    private var bottomSaveBar: some View {
        HStack {
            Button {
                saveTask()
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "checkmark.circle.fill")
                    Text(existingTask == nil ? "Add Chore to \(room.shortTitle)" : "Save Changes")
                }
                .themeFont(.subheadlineStrong, in: theme)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
            }
            .buttonStyle(
                TactileActionButtonStyle(
                    fill: canSave ? theme.accentPrimary : theme.canvasSecondary,
                    foreground: canSave ? theme.onAccentPrimary : theme.secondaryInk
                )
            )
            .disabled(!canSave)
        }
        .padding(.horizontal, 18)
        .padding(.top, 9)
        .padding(.bottom, 8)
        .background {
            ZStack(alignment: .top) {
                theme.canvasBackground.opacity(0.95)
                Rectangle()
                    .fill(theme.borderInk.opacity(0.65))
                    .frame(height: 0.8)
            }
            .ignoresSafeArea(edges: .bottom)
        }
    }

    private var titleAndIconCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text(theme.hudTag("NAME, ROOM & ICON"))
                .themeFont(.microTag, in: theme)
                .foregroundStyle(theme.secondaryInk)

            TextField("e.g., Wash bedsheets, Water plants, Clean desk…", text: $title)
                .themeFont(.cardTitle, in: theme)
                .adhousedInputField()

            VStack(alignment: .leading, spacing: 6) {
                Text("TINY FIRST STEP (OPTIONAL 10-SEC STARTER)")
                    .themeFont(.microTag, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                TextField("e.g., Put on a podcast and grab the spray", text: $firstStep)
                    .themeFont(.body, in: theme)
                    .adhousedInputField()

                Text("MICRO-STEPS (OPTIONAL, ONE PER LINE)")
                    .themeFont(.microTag, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                    .padding(.top, 4)
                TextField("Clear mugs\nWipe counter\nQuick sweep", text: $microStepsText, axis: .vertical)
                    .lineLimit(2...5)
                    .themeFont(.caption, in: theme)
                    .adhousedInputField()
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(RoomCategory.allCases) { category in
                        let selected = room == category
                        let roomColor = theme.roomAccent(for: category)
                        let onRoomColor = theme.onRoomAccent(for: category)
                        Button {
                            HapticsEngine.shared.playMechanicalTap()
                            room = category
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: category.symbolName)
                                Text(category.shortTitle)
                            }
                            .themeFont(.pillLabel, in: theme)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: theme.pillCornerRadius, style: .continuous)
                                    .fill(selected ? roomColor : theme.canvasSecondary)
                            )
                            .foregroundStyle(selected ? onRoomColor : theme.primaryInk)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            ChoreIconPickerView(
                selectedIcon: $iconSymbol,
                accentTint: theme.roomAccent(for: room)
            )
        }
        .padding(15)
        .adhousedCard()
    }

    private var recurrenceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(theme.hudTag("HOW OFTEN IT NEEDS DOING"))
                .themeFont(.microTag, in: theme)
                .foregroundStyle(theme.secondaryInk)

            Picker("Schedule Mode", selection: $scheduleMode) {
                Text("After Last Done").tag(ScheduleMode.rollingFromLastDone)
                Text("Specific Days").tag(ScheduleMode.fixedCalendar)
                Text("When Able").tag(ScheduleMode.flexibleWhenAble)
            }
            .pickerStyle(.segmented)

            Text(scheduleMode.subtitle)
                .themeFont(.caption, in: theme)
                .foregroundStyle(theme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)

            if scheduleMode == .rollingFromLastDone || scheduleMode == .flexibleWhenAble {
                let presets: [(Int, String)] = scheduleMode == .flexibleWhenAble
                    ? [(7, "Anytime This Week"), (14, "Every 2 Weeks"), (30, "Once a Month")]
                    : [(1, "Daily"), (2, "Every 2d"), (3, "Every 3d"), (7, "Weekly"), (14, "Every 2w"), (30, "Monthly")]

                FlowChipLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                    ForEach(presets, id: \.1) { days, label in
                        let selected = intervalUnit == .days && intervalCount == days
                        Button(label) {
                            HapticsEngine.shared.playMechanicalTap()
                            intervalUnit = .days
                            intervalCount = days
                        }
                        .themeFont(.pillLabel, in: theme)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: theme.pillCornerRadius, style: .continuous)
                                .fill(selected ? (scheduleMode == .flexibleWhenAble ? theme.accentSecondary : theme.accentPrimary) : theme.canvasSecondary)
                        )
                        .foregroundStyle(selected ? (scheduleMode == .flexibleWhenAble ? theme.onAccentSecondary : theme.onAccentPrimary) : theme.primaryInk)
                        .buttonStyle(.plain)
                    }
                }

                HStack(spacing: 10) {
                    Stepper(scheduleMode == .flexibleWhenAble ? "Once every **\(intervalCount)**" : "Every **\(intervalCount)**", value: $intervalCount, in: 1...90)
                        .themeFont(.body, in: theme)
                    Picker("Unit", selection: $intervalUnit) {
                        ForEach(IntervalUnit.allCases) { u in
                            Text(intervalCount == 1 ? u.singularLabel : u.pluralLabel).tag(u)
                        }
                    }
                    .pickerStyle(.menu)
                }
            } else {
                let symbols = Calendar.current.shortWeekdaySymbols
                HStack(spacing: 6) {
                    ForEach(1...7, id: \.self) { day in
                        let active = fixedWeekdays.contains(day)
                        Button {
                            HapticsEngine.shared.playMechanicalTap()
                            if active && fixedWeekdays.count > 1 {
                                fixedWeekdays.remove(day)
                            } else {
                                fixedWeekdays.insert(day)
                            }
                        } label: {
                            Text(String(symbols[day - 1].prefix(2)))
                                .themeFont(.captionStrong, in: theme)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(
                                    RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 6 : 9, style: .continuous)
                                        .fill(active ? theme.accentPrimary : theme.canvasSecondary)
                                )
                                .foregroundStyle(active ? theme.onAccentPrimary : theme.primaryInk)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(15)
        .adhousedCard()
    }

    private var effortAndTimeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(theme.hudTag("EFFORT & TIME ESTIMATE"))
                .themeFont(.microTag, in: theme)
                .foregroundStyle(theme.secondaryInk)

            HStack(spacing: 8) {
                ForEach(EnergyLevel.allCases) { level in
                    let active = energyLevel == level
                    Button {
                        HapticsEngine.shared.playMechanicalTap()
                        energyLevel = level
                    } label: {
                        Text(level.badgeText)
                            .themeFont(.pillLabel, in: theme)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(
                                RoundedRectangle(cornerRadius: theme.pillCornerRadius, style: .continuous)
                                    .fill(active ? theme.accentPrimary : theme.canvasSecondary)
                            )
                            .foregroundStyle(active ? theme.onAccentPrimary : theme.primaryInk)
                    }
                    .buttonStyle(.plain)
                }
            }

            FlowChipLayout(horizontalSpacing: 7, verticalSpacing: 7) {
                Text("Approx time:")
                    .themeFont(.captionStrong, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                    .padding(.vertical, 6)

                ForEach(minuteOptions, id: \.self) { mins in
                    let isSelected = estimatedMinutes == mins
                    Button("\(mins) min") {
                        HapticsEngine.shared.playMechanicalTap()
                        estimatedMinutes = mins
                    }
                    .themeFont(.pillLabel, in: theme)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6.5)
                    .background(
                        RoundedRectangle(cornerRadius: theme.pillCornerRadius, style: .continuous)
                            .fill(isSelected ? theme.warmingColor : theme.canvasSecondary)
                    )
                    .foregroundStyle(isSelected ? theme.onWarming : theme.primaryInk)
                    .buttonStyle(.plain)
                }
            }

            if let existingTask,
               let learned = InsightsEngine.learnedDuration(for: existingTask, completions: completions),
               learned.suggestedMinutes != estimatedMinutes {
                Button {
                    HapticsEngine.shared.playMechanicalTap()
                    estimatedMinutes = learned.suggestedMinutes
                    energyLevel = learned.suggestedMinutes <= 5 ? .lowSpoons : (learned.suggestedMinutes <= 15 ? .steady : .deepClean)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "wand.and.stars")
                            .font(.system(size: 11, weight: .bold))
                        Text("Use your ~\(learned.suggestedMinutes)m average (from \(learned.sampleCount) timed runs)")
                            .themeFont(.captionStrong, in: theme)
                    }
                    .foregroundStyle(theme.accentPrimary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 6 : 10, style: .continuous)
                            .fill(theme.accentPrimary.opacity(theme.isDark ? 0.16 : 0.10))
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(15)
        .adhousedCard()
    }

    private var persistentReminderCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            if scheduleMode == .flexibleWhenAble {
                Text(theme.hudTag("REMINDER STYLE · WHEN ABLE"))
                    .themeFont(.microTag, in: theme)
                    .foregroundStyle(theme.accentSecondary)

                Text("Because this is a 'Pick Up When Able' task, it never nags individually or triggers overdue alarms.")
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)

                let digestSummary = ADHOUSEDPreferences.shared.openChoresDigestConfig.summaryText
                VStack(spacing: 8) {
                    Button {
                        HapticsEngine.shared.playMechanicalTap()
                        remindersEnabled = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "calendar.badge.clock")
                                .foregroundStyle(remindersEnabled ? theme.accentSecondary : theme.secondaryInk)
                                .frame(width: 24)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Include in Weekly Summary Ping")
                                    .themeFont(.subheadlineStrong, in: theme)
                                    .foregroundStyle(theme.primaryInk)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text("Counted in your gentle 'X chores open this week' digest (\(digestSummary)).")
                                    .themeFont(.caption, in: theme)
                                    .foregroundStyle(theme.secondaryInk)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer()
                            Image(systemName: remindersEnabled ? "largecircle.fill.circle" : "circle")
                                .foregroundStyle(remindersEnabled ? theme.accentSecondary : theme.secondaryInk)
                        }
                        .padding(11)
                        .background(
                            RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 7 : 12, style: .continuous)
                                .fill(remindersEnabled ? theme.accentSecondary.opacity(0.14) : theme.canvasSecondary)
                        )
                    }
                    .buttonStyle(.plain)

                    Button {
                        HapticsEngine.shared.playMechanicalTap()
                        remindersEnabled = false
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "bell.slash.fill")
                                .foregroundStyle(!remindersEnabled ? theme.accentSecondary : theme.secondaryInk)
                                .frame(width: 24)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("No Reminder at All · Silent")
                                    .themeFont(.subheadlineStrong, in: theme)
                                    .foregroundStyle(theme.primaryInk)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text("Completely silent. Just sits in 'Pick Up When Able' for either person to grab.")
                                    .themeFont(.caption, in: theme)
                                    .foregroundStyle(theme.secondaryInk)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer()
                            Image(systemName: !remindersEnabled ? "largecircle.fill.circle" : "circle")
                                .foregroundStyle(!remindersEnabled ? theme.accentSecondary : theme.secondaryInk)
                        }
                        .padding(11)
                        .background(
                            RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 7 : 12, style: .continuous)
                                .fill(!remindersEnabled ? theme.accentSecondary.opacity(0.14) : theme.canvasSecondary)
                        )
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Toggle(isOn: $remindersEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(theme.hudTag("REPEATING DUE-DAY REMINDERS"))
                            .themeFont(.microTag, in: theme)
                            .foregroundStyle(theme.secondaryInk)
                        Text("Keeps gently reminding you on the due day until marked Done")
                            .themeFont(.caption, in: theme)
                            .foregroundStyle(theme.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .tint(theme.accentPrimary)

                if remindersEnabled {
                    Text("How often to remind you when due:")
                        .themeFont(.captionStrong, in: theme)
                        .foregroundStyle(theme.primaryInk)

                    FlowChipLayout(horizontalSpacing: 7, verticalSpacing: 7) {
                        ForEach(nagOptions, id: \.self) { mins in
                            let label = ChoreTask.humanIntervalText(forMinutes: mins)
                            let active = nagIntervalMinutes == mins
                            Button(label) {
                                HapticsEngine.shared.playMechanicalTap()
                                nagIntervalMinutes = mins
                            }
                            .themeFont(.pillLabel, in: theme)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7.5)
                            .background(
                                RoundedRectangle(cornerRadius: theme.pillCornerRadius, style: .continuous)
                                    .fill(active ? theme.dueNowColor : theme.canvasSecondary)
                            )
                            .foregroundStyle(active ? theme.onDueNow : theme.primaryInk)
                            .buttonStyle(.plain)
                        }
                    }

                    // Progressive Disclosure for Reminder Style & Cutoff Alarm
                    Button {
                        HapticsEngine.shared.playMechanicalTap()
                        withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
                            showReminderStyleDetails.toggle()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: intensityTier.symbolName)
                                .foregroundStyle(theme.dueNowColor)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Style: \(intensityTier.title)")
                                    .themeFont(.captionStrong, in: theme)
                                    .foregroundStyle(theme.primaryInk)
                                if intensityTier == .cutoffSystemAlarm {
                                    Text("Evening alarm at \(alarmCutoffHour):00")
                                        .themeFont(.caption, in: theme)
                                        .foregroundStyle(theme.secondaryInk)
                                }
                            }
                            Spacer()
                            Text(showReminderStyleDetails ? "Hide" : "Change Style")
                                .themeFont(.microTag, in: theme)
                                .foregroundStyle(theme.accentPrimary)
                            Image(systemName: showReminderStyleDetails ? "chevron.up" : "chevron.down")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(theme.secondaryInk)
                        }
                        .padding(11)
                        .background(
                            RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 7 : 11, style: .continuous)
                                .fill(theme.canvasSecondary)
                        )
                    }
                    .buttonStyle(.plain)

                    if showReminderStyleDetails {
                        VStack(spacing: 8) {
                            ForEach(ReminderIntensityTier.allCases) { tier in
                                let active = intensityTier == tier
                                Button {
                                    HapticsEngine.shared.playMechanicalTap()
                                    intensityTier = tier
                                    if tier == .cutoffSystemAlarm {
                                        Task {
                                            #if canImport(AlarmKit)
                                            if #available(iOS 26.1, *) {
                                                _ = await ReminderCoordinator.shared.requestAlarmKitPermission()
                                            }
                                            #endif
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: tier.symbolName)
                                            .foregroundStyle(active ? theme.dueNowColor : theme.secondaryInk)
                                            .frame(width: 24)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(tier.title)
                                                .themeFont(.subheadlineStrong, in: theme)
                                                .foregroundStyle(theme.primaryInk)
                                                .fixedSize(horizontal: false, vertical: true)
                                            Text(tier.explanation)
                                                .themeFont(.caption, in: theme)
                                                .foregroundStyle(theme.secondaryInk)
                                                .multilineTextAlignment(.leading)
                                                .fixedSize(horizontal: false, vertical: true)
                                        }
                                        Spacer()
                                        Image(systemName: active ? "largecircle.fill.circle" : "circle")
                                            .foregroundStyle(active ? theme.dueNowColor : theme.secondaryInk)
                                    }
                                    .padding(11)
                                    .background(
                                        RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 7 : 12, style: .continuous)
                                            .fill(active ? theme.dueNowColor.opacity(0.14) : theme.canvasSecondary)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        if intensityTier == .cutoffSystemAlarm {
                            Stepper("Evening Alarm at **\(alarmCutoffHour):00**", value: $alarmCutoffHour, in: 12...23)
                                .themeFont(.captionStrong, in: theme)
                        }
                    }
                }
            }
        }
        .padding(15)
        .adhousedCard()
    }

    private var householdAssignmentCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(theme.hudTag("WHO DOES THIS CHORE? · FOR TAKING"))
                .themeFont(.microTag, in: theme)
                .foregroundStyle(theme.secondaryInk)

            if members.count > 1 {
                Picker("Assignment", selection: $assignmentMode) {
                    ForEach(AssignmentMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                Text(assignmentMode.subtitle)
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)

                if assignmentMode == .assigned {
                    FlowChipLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                        ForEach(members) { m in
                            let active = (selectedOwnerID ?? members.first?.id) == m.id
                            Button {
                                HapticsEngine.shared.playMechanicalTap()
                                selectedOwnerID = m.id
                            } label: {
                                Text("\(m.emoji) \(m.displayName)")
                                    .themeFont(.pillLabel, in: theme)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: theme.pillCornerRadius, style: .continuous)
                                            .fill(active ? theme.accentSecondary : theme.canvasSecondary)
                                    )
                                    .foregroundStyle(active ? theme.onAccentSecondary : theme.primaryInk)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            if assignmentMode == .anyone || scheduleMode == .flexibleWhenAble {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Claim for this week ('I'll Take It' — auto-returns at week end):")
                        .themeFont(.captionStrong, in: theme)
                        .foregroundStyle(theme.primaryInk)

                    FlowChipLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                        let isUpForGrabs = (claimedByMemberID == nil)
                        Button {
                            HapticsEngine.shared.playMechanicalTap()
                            claimedByMemberID = nil
                        } label: {
                            Text("Up for Grabs")
                                .themeFont(.pillLabel, in: theme)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: theme.pillCornerRadius, style: .continuous)
                                        .fill(isUpForGrabs ? theme.accentSecondary : theme.canvasSecondary)
                                )
                                .foregroundStyle(isUpForGrabs ? theme.onAccentSecondary : theme.primaryInk)
                        }
                        .buttonStyle(.plain)

                        ForEach(members) { m in
                            let isClaimedByM = (claimedByMemberID == m.id)
                            Button {
                                HapticsEngine.shared.playMechanicalTap()
                                claimedByMemberID = m.id
                            } label: {
                                Text("👋 Taken by \(m.emoji) \(m.displayName)")
                                    .themeFont(.pillLabel, in: theme)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: theme.pillCornerRadius, style: .continuous)
                                            .fill(isClaimedByM ? theme.accentSecondary : theme.canvasSecondary)
                                    )
                                    .foregroundStyle(isClaimedByM ? theme.onAccentSecondary : theme.primaryInk)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.top, members.count > 1 ? 4 : 0)
            }
        }
        .padding(15)
        .adhousedCard()
    }

    private var saveToCatalogOptionCard: some View {
        Toggle(isOn: $alsoSaveToCatalog) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Also save to my Chore & Activity Catalog")
                    .themeFont(.subheadlineStrong, in: theme)
                    .foregroundStyle(theme.primaryInk)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Keeps this custom item in your Catalog for future re-use or sharing")
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(theme.accentPrimary)
        .padding(15)
        .adhousedCard()
    }

    private var singleChorePauseCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(theme.hudTag("PAUSE THIS CHORE"))
                .themeFont(.microTag, in: theme)
                .foregroundStyle(theme.warmingColor)

            Toggle(isOn: $isChorePausedUntilDate) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Pause Chore & Reminders Until Date & Time")
                        .themeFont(.subheadlineStrong, in: theme)
                        .foregroundStyle(theme.primaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Silences notifications for this chore without deleting it")
                        .themeFont(.caption, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(theme.warmingColor)

            if isChorePausedUntilDate {
                DatePicker(
                    "Resume At",
                    selection: $chorePausedUntil,
                    in: Date.now.addingTimeInterval(600)...,
                    displayedComponents: [.date, .hourAndMinute]
                )
                .themeFont(.subheadlineStrong, in: theme)
            }
        }
        .padding(15)
        .adhousedCard(highlightTint: isChorePausedUntilDate ? theme.warmingColor : nil)
    }

    private func archiveDeleteCard(_ task: ChoreTask) -> some View {
        Button(role: .destructive) {
            task.isArchived = true
            task.updatedAt = .now
            try? modelContext.save()
            TaskActionService.awaitableReconcileAndReloadWidgets(in: modelContext)
            dismiss()
        } label: {
            HStack {
                Spacer()
                Label("Remove / Archive Chore", systemImage: "trash")
                    .themeFont(.subheadlineStrong, in: theme)
                    .foregroundStyle(theme.urgentColor)
                Spacer()
            }
            .padding(13)
        }
        .adhousedCard(compact: true)
    }

    private var moreOptionsSummary: String {
        let reminderText = remindersEnabled ? "Alerts on (\(nagIntervalMinutes)m)" : "Alerts off"
        let pauseText = isChorePausedUntilDate ? " · Paused" : ""
        return "\(reminderText)\(pauseText)"
    }

    private func populateIfEditing() {
        guard let t = existingTask else {
            selectedOwnerID = members.first?.id
            if theme.preset.isOmarchyQuattroStyle || ADHOUSEDPreferences.shared.iconStylePreference == .omarchyPixelHUD {
                iconSymbol = "omarchy:spark"
            }
            return
        }
        title = t.title
        firstStep = t.firstStep
        microStepsText = t.microStepsText
        iconSymbol = t.iconSymbol
        room = t.room
        scheduleMode = t.scheduleMode
        intervalCount = t.intervalCount
        intervalUnit = t.intervalUnit
        fixedWeekdays = Set(t.fixedWeekdays)
        energyLevel = t.energyLevel
        estimatedMinutes = t.estimatedMinutes
        remindersEnabled = t.remindersEnabled
        nagIntervalMinutes = t.nagIntervalMinutes
        intensityTier = t.intensityTier
        showReminderStyleDetails = (t.intensityTier == .cutoffSystemAlarm)
        alarmCutoffHour = max(12, min(23, t.alarmCutoffMinutes / 60))
        assignmentMode = t.assignmentMode
        selectedOwnerID = t.assignedMemberIDs.first ?? members.first?.id
        claimedByMemberID = t.activeClaimedByMemberID()
        if let paused = t.pausedUntil, paused > .now {
            isChorePausedUntilDate = true
            chorePausedUntil = paused
            showMoreOptions = true
        } else {
            isChorePausedUntilDate = false
            chorePausedUntil = Date.now.addingTimeInterval(2 * 86_400)
        }
        if t.intensityTier == .cutoffSystemAlarm || t.assignmentMode != .anyone {
            showMoreOptions = true
        }
    }

    private func saveTask() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let assignedIDs: [UUID]
        switch assignmentMode {
        case .anyone:
            assignedIDs = []
        case .assigned:
            if let owner = selectedOwnerID ?? members.first?.id {
                assignedIDs = [owner]
            } else {
                assignedIDs = []
            }
        case .alternating:
            assignedIDs = members.map(\.id)
        }

        let trimmedFirstStep = firstStep.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedMicroSteps = microStepsText.trimmingCharacters(in: .whitespacesAndNewlines)

        if let task = existingTask {
            task.title = trimmed
            task.firstStep = trimmedFirstStep
            task.microStepsText = trimmedMicroSteps
            task.iconSymbol = iconSymbol
            task.room = room
            task.scheduleMode = scheduleMode
            task.intervalCount = intervalCount
            task.intervalUnit = intervalUnit
            task.fixedWeekdays = Array(fixedWeekdays)
            task.energyLevel = energyLevel
            task.estimatedMinutes = estimatedMinutes
            task.sprintDurationMinutes = min(15, max(2, estimatedMinutes))
            task.remindersEnabled = remindersEnabled
            task.nagIntervalMinutes = nagIntervalMinutes
            task.intensityTier = intensityTier
            task.alarmCutoffMinutes = alarmCutoffHour * 60
            task.assignmentMode = assignmentMode
            task.assignedMemberIDs = assignedIDs
            task.claimedByMemberID = claimedByMemberID
            task.claimedExpiresAt = claimedByMemberID != nil ? task.defaultClaimExpirationDate(from: .now) : nil
            task.pausedUntil = isChorePausedUntilDate ? chorePausedUntil : nil
            task.deferredUntilDate = isChorePausedUntilDate ? chorePausedUntil : nil
            task.updatedAt = .now
        } else {
            let newTask = ChoreTask(
                householdID: householdID,
                title: trimmed,
                iconSymbol: iconSymbol,
                room: room,
                scheduleMode: scheduleMode,
                intervalUnit: intervalUnit,
                intervalCount: intervalCount,
                fixedRuleKind: .weeklyDays,
                fixedWeekdays: Array(fixedWeekdays),
                lastCompletedAt: nil,
                energyLevel: energyLevel,
                estimatedMinutes: estimatedMinutes,
                remindersEnabled: remindersEnabled,
                nagIntervalMinutes: nagIntervalMinutes,
                intensityTier: intensityTier,
                alarmCutoffMinutes: alarmCutoffHour * 60,
                assignmentMode: assignmentMode,
                assignedMemberIDs: assignedIDs,
                firstStep: trimmedFirstStep,
                microStepsText: trimmedMicroSteps
            )
            newTask.claimedByMemberID = claimedByMemberID
            newTask.claimedExpiresAt = claimedByMemberID != nil ? newTask.defaultClaimExpirationDate(from: .now) : nil
            modelContext.insert(newTask)

            if alsoSaveToCatalog {
                let tpl = StarterChoreTemplate(
                    title: trimmed,
                    iconSymbol: iconSymbol,
                    room: room,
                    scheduleMode: scheduleMode,
                    intervalUnit: intervalUnit,
                    intervalCount: intervalCount,
                    fixedWeekdays: Array(fixedWeekdays),
                    energyLevel: energyLevel,
                    estimatedMinutes: estimatedMinutes,
                    suggestedNagMinutes: nagIntervalMinutes,
                    suggestedTier: intensityTier,
                    recommendedByDefault: false,
                    isCustom: true,
                    firstStep: trimmedFirstStep
                )
                ADHOUSEDPreferences.shared.addOrUpdateCustomCatalogTemplate(tpl)
            }
        }

        try? modelContext.save()
        TaskActionService.awaitableReconcileAndReloadWidgets(in: modelContext)
        HapticsEngine.shared.playMechanicalTap()
        dismiss()
    }
}
