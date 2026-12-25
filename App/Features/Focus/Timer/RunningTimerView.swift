import ADHOUSEDCore
import SwiftUI

/// The countdown: a disk to see the time, the steps to do, and the controls.
struct RunningTimerView<StepHelp: View>: View {
    let timer: FocusTimerSession
    @Binding var hidesNumbers: Bool
    let onDone: () -> Void
    let onPartlyDone: () -> Void
    /// What can be done about a chore that has no steps yet.
    @ViewBuilder let stepHelp: StepHelp
    @Environment(FocusTimerController.self) private var controller
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.periodic(from: firstTick, by: 1)) { timeline in
            countdown(at: timeline.date)
        }
        .modifier(TimerAnnouncer(timer: timer))
    }

    /// A moment after each full second, so rounding never shows the same number twice.
    private var firstTick: Date {
        timer.countdownInterval.lowerBound.addingTimeInterval(0.01)
    }

    private func countdown(at now: Date) -> some View {
        let isTimeUp = timer.isTimeUp(at: now)
        return ScrollView {
            VStack(spacing: 14) {
                TimerFace(timer: timer, now: now, hidesNumbers: $hidesNumbers)
                TimerChore(timer: timer, stepHelp: stepHelp) { index in
                    HapticsEngine.shared.playMechanicalTap()
                    withAnimation(.snappy) { _ = controller.toggleStep(at: index) }
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
        }
        .scrollBounceBehavior(.basedOnSize)
        .defaultScrollAnchor(.center, for: .alignment)
        .bottomBar {
            TimerControls(
                isPaused: timer.isPaused,
                isTimeUp: isTimeUp,
                onDone: onDone,
                onPartlyDone: onPartlyDone,
                onPause: togglePause,
                onAddTime: addTime
            )
        }
        .animation(reduceMotion ? nil : .smooth, value: isTimeUp)
        .sensoryFeedback(trigger: isTimeUp) {
            isTimeUp && preferences.hapticsEnabled ? .success : nil
        }
        .keepsScreenAwake(!timer.isPaused && now < timer.endsAt.addingTimeInterval(graceSeconds))
    }

    /// How long the screen stays on after time is up, long enough to walk back to the phone.
    private var graceSeconds: TimeInterval { 5 * 60 }

    private func togglePause() {
        HapticsEngine.shared.playMechanicalTap()
        controller.togglePause()
    }

    private func addTime() {
        HapticsEngine.shared.playMechanicalTap()
        controller.extend(byMinutes: 5)
    }
}

/// The disk with the time below it. Tapping the disk hides the numbers for people who find them stressful.
private struct TimerFace: View {
    let timer: FocusTimerSession
    let now: Date
    @Binding var hidesNumbers: Bool
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let isTimeUp = timer.isTimeUp(at: now)
        let share = diskShare
        VStack(spacing: 12) {
            Button {
                HapticsEngine.shared.playMechanicalTap()
                hidesNumbers.toggle()
            } label: {
                TimerDisk(timer: timer, isTimeUp: isTimeUp)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .containerRelativeFrame(.vertical) { height, _ in height * share }
            .accessibilityLabel("Time left")
            .accessibilityValue(spokenTimeLeft)
            .accessibilityHint(hidesNumbers ? "Shows the numbers" : "Hides the numbers")
            .accessibilityAddTraits(.updatesFrequently)

            if isTimeUp {
                TimeUpMessage()
            } else {
                numbers
            }
        }
    }

    /// The steps need room too, and at large text sizes they need more of it.
    private var diskShare: CGFloat {
        if dynamicTypeSize.isAccessibilitySize { return 0.4 }
        return timer.steps.isEmpty ? 0.56 : 0.44
    }

    private var numbers: some View {
        VStack(spacing: 0) {
            // Hidden numbers keep their place, so the disk doesn't move when they come and go.
            Text(FocusTimerFormat.clock(timer.remaining(at: now)))
                .themeFont(.numeral, in: theme)
                .monospacedDigit()
                .foregroundStyle(timer.isPaused ? theme.secondaryInk : theme.primaryInk)
                .opacity(hidesNumbers ? 0 : 1)
            Text(timer.isPaused ? "Paused" : "of \(FocusTimerFormat.minutes(plannedMinutes))")
                .themeFont(.caption, in: theme)
                .foregroundStyle(theme.secondaryInk)
                .opacity(hidesNumbers && !timer.isPaused ? 0 : 1)
        }
        .accessibilityHidden(true)
    }

    private var plannedMinutes: Int { Int((timer.plannedSeconds / 60).rounded()) }

    private var spokenTimeLeft: String {
        guard !timer.isTimeUp(at: now) else { return "None, time's up" }
        let left = TimerSpeech.duration(seconds: timer.remaining(at: now))
        return timer.isPaused ? "\(left), paused" : left
    }
}

private struct TimeUpMessage: View {
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(spacing: 4) {
            Text("Time's up")
                .themeFont(.numeral, in: theme)
                .foregroundStyle(theme.primaryInk)
                .accessibilityAddTraits(.isHeader)
            Text("Finished, or a little longer?")
                .themeFont(.body, in: theme)
                .foregroundStyle(theme.secondaryInk)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// What the timer is for. Without steps the title is all there is, so it gets the room.
private struct TimerChore<StepHelp: View>: View {
    let timer: FocusTimerSession
    let stepHelp: StepHelp
    let onToggleStep: (Int) -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(spacing: 12) {
            SalientText(
                timer.taskTitle,
                style: timer.steps.isEmpty ? .title : .cardTitle,
                color: timer.steps.isEmpty ? theme.primaryInk : theme.secondaryInk
            )
            .multilineTextAlignment(.center)
            .accessibilityAddTraits(.isHeader)
            // Above the steps, because what's below them may be out of sight.
            stepHelp
            if !timer.steps.isEmpty {
                TimerStepList(timer: timer, onToggle: onToggleStep)
            }
        }
        .padding(.top, 8)
    }
}
