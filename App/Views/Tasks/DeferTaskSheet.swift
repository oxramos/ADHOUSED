import SwiftUI
import SwiftData
import ADHOUSEDCore

struct DeferTaskSheet: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query private var households: [Household]

    let task: ChoreTask
    let onStartTwoMinuteSprintInstead: () -> Void
    var onOpenVacationBreakMode: (() -> Void)? = nil

    @State private var selectedReason: String = "Low energy or busy today"
    @State private var showReasonOptions: Bool = false
    @State private var useCustomPauseDate: Bool = false
    @State private var customPauseUntil: Date = Date.now.addingTimeInterval(2 * 86_400)

    private let reasons = [
        "Low energy or busy today",
        "Away from home tonight",
        "Missing supplies right now",
        "Planning to do it later"
    ]

    var body: some View {
        ZStack {
            theme.canvasBackground.ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Label(theme.hudTag("NOT NOW · FLEXIBLE"), systemImage: "clock.arrow.circlepath")
                            .themeFont(.microTag, in: theme)
                            .foregroundStyle(theme.warmingColor)
                        Spacer()
                        Button("Cancel") { dismiss() }
                            .themeFont(.subheadlineStrong, in: theme)
                            .foregroundStyle(theme.secondaryInk)
                            .frame(minHeight: 44)
                    }

                    SalientText(
                        "When should \"\(task.title)\" come back?",
                        style: .sectionTitle,
                        color: theme.primaryInk
                    )

                    // Quick 2-Minute Focus Option
                    Button {
                        onStartTwoMinuteSprintInstead()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "timer")
                                .font(.title2)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Or try just 2 minutes right now?")
                                    .themeFont(.subheadlineStrong, in: theme)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text("Even a tiny start counts — tap to start a 2m timer.")
                                    .themeFont(.caption, in: theme)
                                    .opacity(0.9)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer()
                        }
                        .padding(14)
                    }
                    .buttonStyle(
                        TactileActionButtonStyle(
                            fill: theme.accentPrimary,
                            foreground: theme.onAccentPrimary
                        )
                    )

                    // 1-Tap Snooze Presets Grid
                    VStack(alignment: .leading, spacing: 9) {
                        Text(theme.hudTag("SNOOZE UNTIL"))
                            .themeFont(.microTag, in: theme)
                            .foregroundStyle(theme.secondaryInk)

                        LazyVGrid(
                            columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                            spacing: 8
                        ) {
                            ForEach(TaskActionService.SnoozePreset.allCases) { preset in
                                let target = TaskActionService.resolveSnoozeDate(preset, household: households.first)
                                Button {
                                    HapticsEngine.shared.playMechanicalTap()
                                    try? TaskActionService.snoozeTask(
                                        taskID: task.id,
                                        preset: preset,
                                        reasonTag: selectedReason,
                                        byMemberID: ADHOUSEDPreferences.shared.activeMemberID,
                                        in: modelContext
                                    )
                                    dismiss()
                                } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 6) {
                                            Image(systemName: preset.iconSymbol)
                                                .font(.system(size: 12, weight: .bold))
                                                .foregroundStyle(theme.warmingColor)
                                            Text(preset.title)
                                                .themeFont(.subheadlineStrong, in: theme)
                                                .foregroundStyle(theme.primaryInk)
                                                .lineLimit(1)
                                            Spacer(minLength: 0)
                                        }
                                        Text(formattedPresetTime(target))
                                            .themeFont(.caption, in: theme)
                                            .foregroundStyle(theme.secondaryInk)
                                            .lineLimit(1)
                                    }
                                    .padding(11)
                                    .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                                    .adhousedCard(compact: true)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Skip Current Occurrence (Non-shame cycle reset without logging completion)
                    Button {
                        HapticsEngine.shared.playMechanicalTap()
                        try? TaskActionService.skipCurrentOccurrence(taskID: task.id, in: modelContext)
                        dismiss()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "forward.end.fill")
                                .font(.headline)
                                .foregroundStyle(theme.accentSecondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Skip This Time")
                                    .themeFont(.subheadlineStrong, in: theme)
                                    .foregroundStyle(theme.primaryInk)
                                Text("Clears it until the next cycle without logging it as done.")
                                    .themeFont(.caption, in: theme)
                                    .foregroundStyle(theme.secondaryInk)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer()
                        }
                        .padding(12)
                        .adhousedCard(highlightTint: theme.accentSecondary, compact: true)
                    }
                    .buttonStyle(.plain)

                    // Optional Reason Picker (Collapsed by default to cut decision clutter)
                    VStack(alignment: .leading, spacing: 8) {
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                showReasonOptions.toggle()
                            }
                        } label: {
                            HStack {
                                Text("Optional note: \(selectedReason)")
                                    .themeFont(.captionStrong, in: theme)
                                    .foregroundStyle(theme.secondaryInk)
                                Spacer()
                                Image(systemName: showReasonOptions ? "chevron.up" : "chevron.down")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(theme.secondaryInk)
                            }
                            .frame(minHeight: 36)
                        }
                        .buttonStyle(.plain)

                        if showReasonOptions {
                            ForEach(reasons, id: \.self) { reason in
                                let chosen = selectedReason == reason
                                Button {
                                    HapticsEngine.shared.playMechanicalTap()
                                    selectedReason = reason
                                } label: {
                                    HStack {
                                        Text(reason)
                                            .themeFont(.bodyStrong, in: theme)
                                            .foregroundStyle(theme.primaryInk)
                                            .fixedSize(horizontal: false, vertical: true)
                                        Spacer()
                                        Image(systemName: chosen ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(chosen ? theme.warmingColor : theme.secondaryInk)
                                    }
                                    .padding(10)
                                    .background(
                                        RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 7 : 11, style: .continuous)
                                            .fill(chosen ? theme.warmingColor.opacity(0.16) : theme.cardSurface)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if let onOpenVacationBreakMode {
                        Button {
                            HapticsEngine.shared.playMechanicalTap()
                            onOpenVacationBreakMode()
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "tree.fill")
                                    .font(.headline)
                                    .foregroundStyle(theme.warmingColor)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Going out of town or on a break?")
                                        .themeFont(.captionStrong, in: theme)
                                        .foregroundStyle(theme.primaryInk)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Text("Pause ALL chores & notifications across a date range")
                                        .themeFont(.caption, in: theme)
                                        .foregroundStyle(theme.secondaryInk)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(theme.secondaryInk)
                            }
                            .padding(12)
                            .adhousedCard(highlightTint: theme.warmingColor, compact: true)
                        }
                        .buttonStyle(.plain)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Toggle(isOn: $useCustomPauseDate) {
                            Text("Pause until a custom Date & Time")
                                .themeFont(.captionStrong, in: theme)
                                .foregroundStyle(theme.primaryInk)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .tint(theme.warmingColor)

                        if useCustomPauseDate {
                            DatePicker(
                                "Resume Chore At",
                                selection: $customPauseUntil,
                                in: Date.now.addingTimeInterval(900)...,
                                displayedComponents: [.date, .hourAndMinute]
                            )
                            .themeFont(.captionStrong, in: theme)

                            Button {
                                HapticsEngine.shared.playMechanicalTap()
                                try? TaskActionService.pauseSingleTaskUntil(
                                    taskID: task.id,
                                    resumeDate: customPauseUntil,
                                    in: modelContext
                                )
                                dismiss()
                            } label: {
                                Text("Pause Until \(customPauseUntil.formatted(date: .abbreviated, time: .shortened))")
                                    .themeFont(.subheadlineStrong, in: theme)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                            }
                            .buttonStyle(TactileActionButtonStyle(fill: theme.warmingColor, foreground: theme.onWarming))
                        }
                    }
                    .padding(12)
                    .adhousedCard(compact: true)
                }
                .padding(20)
            }
        }
        .presentationDetents([.fraction(0.86), .large])
        .presentationDragIndicator(.visible)
    }

    private func formattedPresetTime(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) {
            return date.formatted(date: .omitted, time: .shortened)
        }
        return date.formatted(.dateTime.weekday(.abbreviated).hour().minute())
    }
}
