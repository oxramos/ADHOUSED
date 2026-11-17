import SwiftUI
import SwiftData
import ADHOUSEDCore

struct SprintTimerOverlayView: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Bindable var session: AppSessionViewModel
    let task: ChoreTask

    private let presetMinutes = [2, 5, 10, 15]

    var body: some View {
        ZStack {
            theme.canvasBackground.ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 18) {
                    HStack {
                        Label(theme.hudTag("FOCUS TIMER"), systemImage: "timer")
                            .themeFont(.microTag, in: theme)
                            .foregroundStyle(theme.warmingColor)
                        Spacer()
                        Button("Minimize") {
                            dismiss()
                        }
                        .themeFont(.subheadlineStrong, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                    }

                    VStack(spacing: 6) {
                        SalientText(
                            task.title,
                            style: .sectionTitle,
                            color: theme.primaryInk
                        )
                        .multilineTextAlignment(.center)

                        Text("Quick countdown timer — stays visible on your Lock Screen while running.")
                            .themeFont(.caption, in: theme)
                            .foregroundStyle(theme.secondaryInk)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    TimelineView(.periodic(from: .now, by: 0.25)) { timeline in
                        let active = session.activeSprint?.taskID == task.id ? session.activeSprint : nil
                        let totalSec = Double(active?.durationSeconds ?? (task.sprintDurationMinutes * 60))
                        let remSec = active != nil ? max(0, active!.targetEndDate.timeIntervalSince(timeline.date)) : totalSec
                        let progress = totalSec > 0 ? (remSec / totalSec) : 1.0
                        let mins = Int(remSec) / 60
                        let secs = Int(remSec) % 60

                        ZStack {
                            Circle()
                                .stroke(theme.canvasSecondary, lineWidth: 15)
                                .frame(width: 192, height: 192)

                            Circle()
                                .trim(from: 0, to: max(0.02, progress))
                                .stroke(
                                    progress > 0.3 ? theme.accentPrimary : theme.dueNowColor,
                                    style: StrokeStyle(lineWidth: 15, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                                .frame(width: 192, height: 192)
                                .animation(.linear(duration: 0.25), value: progress)

                            VStack(spacing: 5) {
                                ChoreIconBadgeView(
                                    iconSymbol: task.iconSymbol,
                                    tint: theme.accentPrimary,
                                    size: 34
                                )
                                Text(String(format: "%02d:%02d", mins, secs))
                                    .font(.system(size: 40, weight: .black, design: theme.isTerminalHUD ? .monospaced : .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(theme.primaryInk)
                                Text(remSec > 0 ? "IN PROGRESS" : "TIME'S UP")
                                    .themeFont(.microTag, in: theme)
                                    .foregroundStyle(remSec > 0 ? theme.secondaryInk : theme.dueNowColor)
                            }
                        }
                        .padding(.vertical, 4)
                    }

                    HStack(spacing: 8) {
                        ForEach(presetMinutes, id: \.self) { mins in
                            let activeSecs = session.activeSprint?.taskID == task.id ? session.activeSprint?.durationSeconds : nil
                            let isCurrent = (activeSecs ?? (task.sprintDurationMinutes * 60)) == mins * 60
                            Button {
                                task.sprintDurationMinutes = mins
                                try? modelContext.save()
                                session.startBeatTheClockSprint(for: task, minutes: mins)
                            } label: {
                                Text("\(mins) min")
                                    .themeFont(.pillLabel, in: theme)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                            }
                            .buttonStyle(
                                TactileActionButtonStyle(
                                    fill: isCurrent ? theme.warmingColor : theme.cardSurface,
                                    foreground: isCurrent ? theme.onWarming : theme.primaryInk
                                )
                            )
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 12)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 10) {
                    Button {
                        let elapsed: Int? = {
                            guard let active = session.activeSprint, active.taskID == task.id else { return nil }
                            return max(1, Int(Date().timeIntervalSince(active.startedAt)))
                        }()
                        session.triggerCompletionWithToast(task: task, sprintSeconds: elapsed, in: modelContext)
                        dismiss()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                            Text("Finished — Mark Chore Done!")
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

                    Button("Stop Timer Without Completing") {
                        session.cancelActiveSprint()
                        dismiss()
                    }
                    .themeFont(.captionStrong, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                    .padding(.vertical, 4)
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 12)
                .background(theme.canvasBackground.opacity(0.95))
            }
        }
        .presentationDetents([.fraction(0.84), .large])
        .presentationDragIndicator(.visible)
    }
}
