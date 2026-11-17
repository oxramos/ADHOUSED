import SwiftUI
import SwiftData
import ADHOUSEDCore

struct PickOneFocusSheet: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Bindable var session: AppSessionViewModel
    let snapshot: DashboardSnapshot
    let activeMember: HouseholdMember?

    @State private var checkedStepIndices: Set<Int> = []

    private var candidatePool: [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)] {
        let filteredActionable = snapshot.prioritizedFiltered.filter {
            $0.snapshot.isActionableToday || $0.snapshot.isOpenFlexiblePickup
        }
        return filteredActionable.isEmpty ? snapshot.prioritizedAllUnfiltered : snapshot.prioritizedFiltered
    }

    private var pickedPair: (task: ChoreTask, snapshot: TaskFreshnessSnapshot)? {
        guard let picked = DayPlanner.pickOne(
            from: candidatePool,
            excluding: session.pickOneExcludedIDs,
            capacity: snapshot.activeCapacity,
            memberID: activeMember?.id
        ) else {
            return nil
        }
        return candidatePool.first(where: { $0.task.id == picked.id })
    }

    private var remainingAlternativesCount: Int {
        let actionableIDs = Set(
            candidatePool
                .filter { $0.snapshot.isActionableToday || $0.snapshot.isOpenFlexiblePickup }
                .map(\.task.id)
        )
        return max(0, actionableIDs.count - 1)
    }

    var body: some View {
        ZStack {
            theme.canvasBackground.ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Label(theme.hudTag("PICK ONE FOR ME"), systemImage: "die.face.5.fill")
                            .themeFont(.microTag, in: theme)
                            .foregroundStyle(theme.accentPrimary)
                        Spacer()
                        Button("Close") { dismiss() }
                            .themeFont(.subheadlineStrong, in: theme)
                            .foregroundStyle(theme.secondaryInk)
                            .frame(minHeight: 44)
                    }

                    if let pair = pickedPair {
                        let task = pair.task
                        let taskSnap = pair.snapshot
                        let roomColor = theme.roomAccent(for: task.room)

                        VStack(alignment: .leading, spacing: 16) {
                            HStack(spacing: 12) {
                                ChoreIconBadgeView(
                                    iconSymbol: task.iconSymbol,
                                    tint: roomColor,
                                    size: 52
                                )

                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        Text(task.room.shortTitle.uppercased())
                                            .themeFont(.microTag, in: theme)
                                            .foregroundStyle(roomColor)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 3)
                                            .background(
                                                RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 4 : 6, style: .continuous)
                                                    .fill(roomColor.opacity(theme.isDark ? 0.17 : 0.12))
                                            )

                                        Text("~\(task.estimatedMinutes)m · \(task.energyLevel.badgeText)")
                                            .themeFont(.captionStrong, in: theme)
                                            .foregroundStyle(theme.secondaryInk)
                                    }

                                    Text(taskSnap.cadenceSummary)
                                        .themeFont(.caption, in: theme)
                                        .foregroundStyle(theme.secondaryInk)
                                }

                                Spacer(minLength: 0)
                            }

                            SalientText(
                                task.title,
                                style: .sectionTitle,
                                color: theme.primaryInk,
                                lineLimit: nil
                            )

                            if !task.firstStep.isEmpty {
                                HStack(alignment: .top, spacing: 9) {
                                    Image(systemName: "play.circle.fill")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(theme.accentPrimary)
                                        .padding(.top, 1)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("TINY FIRST STEP")
                                            .themeFont(.microTag, in: theme)
                                            .foregroundStyle(theme.accentPrimary)
                                        Text(task.firstStep)
                                            .themeFont(.bodyStrong, in: theme)
                                            .foregroundStyle(theme.primaryInk)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(12)
                                .background(
                                    RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 7 : 12, style: .continuous)
                                        .fill(theme.accentPrimary.opacity(theme.isDark ? 0.16 : 0.10))
                                )
                                .overlay {
                                    RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 7 : 12, style: .continuous)
                                        .strokeBorder(theme.accentPrimary.opacity(0.32), lineWidth: 0.9)
                                }
                            }

                            if !task.microSteps.isEmpty {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("CHECK OFF AS YOU GO")
                                        .themeFont(.microTag, in: theme)
                                        .foregroundStyle(theme.secondaryInk)

                                    ForEach(Array(task.microSteps.enumerated()), id: \.offset) { idx, step in
                                        let isChecked = checkedStepIndices.contains(idx)
                                        Button {
                                            HapticsEngine.shared.playMechanicalTap()
                                            if isChecked {
                                                checkedStepIndices.remove(idx)
                                            } else {
                                                checkedStepIndices.insert(idx)
                                            }
                                        } label: {
                                            HStack(spacing: 10) {
                                                Image(systemName: isChecked ? "checkmark.square.fill" : "square")
                                                    .font(.system(size: 16, weight: .bold))
                                                    .foregroundStyle(isChecked ? theme.freshColor : theme.secondaryInk)
                                                Text(step)
                                                    .themeFont(.body, in: theme)
                                                    .strikethrough(isChecked, color: theme.secondaryInk)
                                                    .foregroundStyle(isChecked ? theme.secondaryInk : theme.primaryInk)
                                                    .fixedSize(horizontal: false, vertical: true)
                                                Spacer(minLength: 0)
                                            }
                                            .frame(minHeight: 36)
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(12)
                                .background(
                                    RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 7 : 12, style: .continuous)
                                        .fill(theme.canvasSecondary.opacity(0.7))
                                )
                            }
                        }
                        .padding(18)
                        .adhousedCard(highlightTint: roomColor, leadingStripe: roomColor)
                        .onChange(of: task.id) { _, _ in
                            checkedStepIndices = []
                        }

                        // Primary Actions
                        VStack(spacing: 10) {
                            Button {
                                HapticsEngine.shared.playMechanicalTap()
                                session.presentingPickOneSheet = false
                                session.startBeatTheClockSprint(for: task, minutes: 2)
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                    session.presentingSprintSheetForTask = task
                                }
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "timer")
                                        .font(.system(size: 16, weight: .bold))
                                    Text("Start Just 2 Minutes")
                                }
                                .themeFont(.subheadlineStrong, in: theme)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 15)
                            }
                            .buttonStyle(
                                TactileActionButtonStyle(
                                    fill: theme.accentPrimary,
                                    foreground: theme.onAccentPrimary
                                )
                            )

                            Button {
                                session.pickOneExcludedIDs.remove(task.id)
                                session.triggerCompletionWithToast(task: task, in: modelContext)
                                dismiss()
                            } label: {
                                HStack(spacing: 7) {
                                    Image(systemName: "checkmark.circle.fill")
                                    Text("Already Did It — Mark Done")
                                }
                                .themeFont(.subheadlineStrong, in: theme)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                            }
                            .buttonStyle(
                                TactileActionButtonStyle(
                                    fill: theme.freshColor.opacity(theme.isDark ? 0.25 : 0.16),
                                    foreground: theme.primaryInk
                                )
                            )

                            HStack(spacing: 10) {
                                Button {
                                    HapticsEngine.shared.playMechanicalTap()
                                    if remainingAlternativesCount == 0 {
                                        session.pickOneExcludedIDs.removeAll()
                                    } else {
                                        session.pickOneExcludedIDs.insert(task.id)
                                        // If all actionable candidates were excluded, reset cycle keeping only the current one out
                                        if DayPlanner.pickOne(
                                            from: candidatePool,
                                            excluding: session.pickOneExcludedIDs,
                                            capacity: snapshot.activeCapacity,
                                            memberID: activeMember?.id
                                        )?.id == task.id {
                                            session.pickOneExcludedIDs = [task.id]
                                        }
                                    }
                                    checkedStepIndices = []
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "shuffle")
                                        Text("Shuffle")
                                    }
                                    .themeFont(.pillLabel, in: theme)
                                    .frame(maxWidth: .infinity)
                                    .frame(minHeight: 44)
                                }
                                .buttonStyle(
                                    TactileActionButtonStyle(
                                        fill: theme.cardSurface,
                                        foreground: theme.primaryInk
                                    )
                                )
                                .disabled(remainingAlternativesCount == 0)

                                Button {
                                    HapticsEngine.shared.playMechanicalTap()
                                    session.presentingPickOneSheet = false
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                        session.deferringTask = task
                                    }
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "clock.arrow.circlepath")
                                        Text("Not Now…")
                                    }
                                    .themeFont(.pillLabel, in: theme)
                                    .frame(maxWidth: .infinity)
                                    .frame(minHeight: 44)
                                }
                                .buttonStyle(
                                    TactileActionButtonStyle(
                                        fill: theme.cardSurface,
                                        foreground: theme.primaryInk
                                    )
                                )
                            }
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 12) {
                                ChoreIconBadgeView(
                                    iconSymbol: "omarchy:spark",
                                    tint: theme.freshColor,
                                    size: 46
                                )
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Nothing due right now!")
                                        .themeFont(.cardTitle, in: theme)
                                        .foregroundStyle(theme.primaryInk)
                                    Text("You're caught up on your current list. Enjoy the win.")
                                        .themeFont(.caption, in: theme)
                                        .foregroundStyle(theme.secondaryInk)
                                }
                            }
                        }
                        .padding(18)
                        .adhousedCard(highlightTint: theme.freshColor, leadingStripe: theme.freshColor)
                    }
                }
                .padding(20)
            }
        }
        .presentationDetents([.fraction(0.82), .large])
        .presentationDragIndicator(.visible)
    }
}
