import SwiftUI
import SwiftData
import ADHOUSEDCore

private struct TimeTimerWedgeShape: Shape {
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) * 0.5
        let clamped = max(0.0, min(1.0, progress))
        path.move(to: center)
        path.addArc(
            center: center,
            radius: radius,
            startAngle: .degrees(-90),
            endAngle: .degrees(-90 + 360.0 * clamped),
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

struct SprintTimerOverlayView: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Bindable var session: AppSessionViewModel
    let task: ChoreTask

    @State private var checkedSteps: Set<String> = []
    @State private var useWedgeVisual: Bool = false
    @State private var didPlayHalfwayCue: Bool = false
    private let presetMinutes = [2, 5, 10, 15]

    private var timerChecklistItems: [String] {
        var items: [String] = []
        if !task.firstStep.isEmpty {
            items.append(task.firstStep)
        }
        for step in task.microSteps where step != task.firstStep {
            items.append(step)
        }
        return items
    }

    private var elapsedSecondsIfActive: Int? {
        guard let active = session.activeSprint, active.taskID == task.id else { return nil }
        return max(1, Int(Date().timeIntervalSince(active.startedAt)))
    }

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
                        Picker("Timer Style", selection: $useWedgeVisual) {
                            Image(systemName: "circle.dotted").tag(false)
                            Image(systemName: "chart.pie.fill").tag(true)
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 96)
                        .accessibilityLabel("Switch between ring and visual time wedge")

                        Button("Minimize") {
                            dismiss()
                        }
                        .themeFont(.subheadlineStrong, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                        .padding(.leading, 8)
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
                        let crossedHalfway = active != nil && progress <= 0.5 && remSec > 10
                        let activeColor = progress > 0.3 ? theme.accentPrimary : theme.dueNowColor

                        VStack(spacing: 12) {
                            ZStack {
                                if useWedgeVisual {
                                    Circle()
                                        .fill(theme.canvasSecondary)
                                        .frame(width: 192, height: 192)

                                    TimeTimerWedgeShape(progress: max(0.015, progress))
                                        .fill(activeColor.opacity(0.28))
                                        .frame(width: 192, height: 192)
                                        .animation(reduceMotion ? nil : .linear(duration: 0.25), value: progress)

                                    Circle()
                                        .stroke(activeColor.opacity(0.65), lineWidth: 4)
                                        .frame(width: 192, height: 192)
                                } else {
                                    Circle()
                                        .stroke(theme.canvasSecondary, lineWidth: 15)
                                        .frame(width: 192, height: 192)

                                    Circle()
                                        .trim(from: 0, to: max(0.02, progress))
                                        .stroke(
                                            activeColor,
                                            style: StrokeStyle(lineWidth: 15, lineCap: .round)
                                        )
                                        .rotationEffect(.degrees(-90))
                                        .frame(width: 192, height: 192)
                                        .animation(reduceMotion ? nil : .linear(duration: 0.25), value: progress)
                                }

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
                                    Text(remSec > 0 ? (crossedHalfway ? "HALFWAY THERE" : "IN PROGRESS") : "TIME'S UP")
                                        .themeFont(.microTag, in: theme)
                                        .foregroundStyle(remSec > 0 ? theme.secondaryInk : theme.dueNowColor)
                                }
                            }
                            .padding(.vertical, 4)
                            .onChange(of: crossedHalfway) { _, nowCrossed in
                                if nowCrossed && !didPlayHalfwayCue {
                                    didPlayHalfwayCue = true
                                    HapticsEngine.shared.playMechanicalTap()
                                }
                            }

                            if active != nil && remSec <= 30 {
                                Button {
                                    didPlayHalfwayCue = false
                                    session.extendActiveSprint(additionalMinutes: 2)
                                } label: {
                                    Label("+2 Min (Keep Going)", systemImage: "plus.circle.fill")
                                        .themeFont(.pillLabel, in: theme)
                                        .padding(.horizontal, 14)
                                        .frame(minHeight: 38)
                                }
                                .buttonStyle(
                                    TactileActionButtonStyle(
                                        fill: theme.warmingColor,
                                        foreground: theme.onWarming
                                    )
                                )
                            }
                        }
                    }

                    HStack(spacing: 8) {
                        ForEach(presetMinutes, id: \.self) { mins in
                            let activeSecs = session.activeSprint?.taskID == task.id ? session.activeSprint?.durationSeconds : nil
                            let isCurrent = (activeSecs ?? (task.sprintDurationMinutes * 60)) == mins * 60
                            Button {
                                didPlayHalfwayCue = false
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

                    if !timerChecklistItems.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(theme.hudTag("TINY STEPS"))
                                .themeFont(.microTag, in: theme)
                                .foregroundStyle(theme.accentPrimary)

                            ForEach(timerChecklistItems, id: \.self) { step in
                                let isDone = checkedSteps.contains(step)
                                Button {
                                    HapticsEngine.shared.playMechanicalTap()
                                    if isDone {
                                        checkedSteps.remove(step)
                                    } else {
                                        checkedSteps.insert(step)
                                    }
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                                            .font(.system(size: 16, weight: .bold))
                                            .foregroundStyle(isDone ? theme.freshColor : theme.secondaryInk)
                                        Text(step)
                                            .themeFont(.body, in: theme)
                                            .strikethrough(isDone, color: theme.secondaryInk)
                                            .foregroundStyle(isDone ? theme.secondaryInk : theme.primaryInk)
                                            .multilineTextAlignment(.leading)
                                            .fixedSize(horizontal: false, vertical: true)
                                        Spacer(minLength: 0)
                                    }
                                    .frame(minHeight: 36)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(14)
                        .adhousedCard(compact: true)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 12)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 9) {
                    Button {
                        session.triggerCompletionWithToast(
                            task: task,
                            sprintSeconds: elapsedSecondsIfActive,
                            in: modelContext
                        )
                        dismiss()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                            Text("Finished — Mark Chore Done!")
                        }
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

                    HStack(spacing: 10) {
                        Button {
                            session.triggerPartialCompletionWithToast(
                                task: task,
                                sprintSeconds: elapsedSecondsIfActive,
                                in: modelContext
                            )
                            dismiss()
                        } label: {
                            Label("Did Some (Partial)", systemImage: "battery.50percent")
                                .themeFont(.pillLabel, in: theme)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 40)
                        }
                        .buttonStyle(
                            TactileActionButtonStyle(
                                fill: theme.cardSurface,
                                foreground: theme.primaryInk
                            )
                        )

                        Button {
                            session.cancelActiveSprint()
                            dismiss()
                        } label: {
                            Text("Stop Timer")
                                .themeFont(.pillLabel, in: theme)
                                .foregroundStyle(theme.secondaryInk)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 40)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 12)
                .background(theme.canvasBackground.opacity(0.95))
            }
        }
        .presentationDetents([.fraction(0.86), .large])
        .presentationDragIndicator(.visible)
    }
}
