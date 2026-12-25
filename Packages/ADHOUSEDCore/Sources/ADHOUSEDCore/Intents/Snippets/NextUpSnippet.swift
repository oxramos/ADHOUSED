#if os(iOS)
import AppIntents
import SwiftUI

/// What's next, and the two things to do about it. A chore that was finished from here a moment ago comes first, with
/// a way back.
struct NextUpSnippet: View {
    let nextUp: NextUp
    let look: WidgetLook

    var body: some View {
        SnippetCard(look: look) {
            if let chore = nextUp.justDone {
                JustDoneLine(chore: chore)
                WidgetHairline()
            }
            switch nextUp.state {
            case .timer(let timer):
                TimerSection(timer: timer, date: nextUp.date)
            case .chore(let chore, let timerMinutes):
                ChoreSection(chore: chore, timerMinutes: timerMinutes)
            case .message(let message):
                SnippetMessage(message: message)
                if case .addChore = message.route {
                    Button("Add a chore", systemImage: "plus", intent: OpenScreenIntent(.addChore))
                        .buttonStyle(.ad(.primary, expands: true))
                }
            }
        }
    }
}

private struct JustDoneLine: View {
    @Environment(\.adhousedTheme) private var theme
    let chore: ChoreEntity

    var body: some View {
        HStack(spacing: 10) {
            CheckCircle(isDone: true, size: 26)
            Text("\(chore.title) is done")
                .themeFont(.bodyStrong, in: theme)
                .foregroundStyle(theme.primaryInk)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Undo", intent: UndoCompleteTaskIntent(taskIDString: chore.id))
                .buttonStyle(.ad(.quiet, size: .small))
                .accessibilityLabel("Undo \(chore.title)")
        }
        // The button's target is taller than the line needs to be.
        .padding(.vertical, -6)
    }
}

/// The chore to do now, how to begin, and a short timer to make beginning easy.
private struct ChoreSection: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let chore: WidgetChore
    let timerMinutes: Int

    var body: some View {
        Button(intent: OpenChoreIntent(ChoreEntity(chore))) {
            HStack(spacing: 14) {
                if !dynamicTypeSize.isAccessibilitySize {
                    WidgetDial(chore: chore, size: 60)
                }
                VStack(alignment: .leading, spacing: 3) {
                    WidgetChoreTitle(chore: chore, style: .title, lineLimit: 2)
                        .minimumScaleFactor(0.8)
                    WidgetFacts(chore: chore, style: .body)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(chore.title), \(chore.spokenFacts)")
        .accessibilityHint("Shows details")

        if !chore.firstStep.isEmpty {
            Text("Start with: \(chore.firstStep)")
                .themeFont(.body, in: theme)
                .foregroundStyle(theme.primaryInk)
                .lineLimit(3)
        }

        SnippetButtons {
            Button(
                "Start \(FocusTimerFormat.minutes(timerMinutes))",
                systemImage: "timer",
                intent: StartTimerIntent(taskIDString: chore.id.uuidString, minutes: timerMinutes)
            )
        } other: {
            // Not just "Done", because that's what the system calls the button that puts the snippet away.
            Button("Mark done", intent: CompleteTaskIntent(fromSnippet: chore.id))
        }
    }
}

/// The timer that's on, and what to do about it.
private struct TimerSection: View {
    @Environment(\.adhousedTheme) private var theme
    let timer: FocusTimerSession
    let date: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(timer.taskTitle)
                .themeFont(.cardTitle, in: theme)
                .lineLimit(2)
            time
            if let step = timer.nextStep, !isTimeUp {
                Text("Now: \(step)")
                    .themeFont(.body, in: theme)
                    .lineLimit(3)
            }
        }
        .foregroundStyle(theme.primaryInk)
        .accessibilityElement(children: .combine)

        if isTimeUp {
            SnippetButtons {
                markDoneButton
            } other: {
                Button("5 more minutes", intent: ExtendTimerIntent(minutes: 5))
            }
        } else if timer.isPaused {
            SnippetButtons {
                Button("Resume timer", systemImage: "play.fill", intent: ToggleTimerIntent())
            } other: {
                Button("Mark done", intent: CompleteTaskIntent(fromSnippet: timer.taskID))
            }
        } else {
            SnippetButtons {
                markDoneButton
            } other: {
                Button("Stop timer", intent: StopTimerIntent())
            }
        }
    }

    private var isTimeUp: Bool { timer.isTimeUp(at: date) }

    @ViewBuilder private var time: some View {
        if isTimeUp {
            Text("Time's up")
                .themeFont(.title, in: theme)
        } else if timer.isPaused {
            Text("Paused, \(FocusTimerFormat.clock(timer.remaining(at: date))) left")
                .themeFont(.title, in: theme)
                .monospacedDigit()
        } else {
            Text(timerInterval: timer.countdownInterval, countsDown: true)
                .themeFont(.numeral, in: theme)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                // A text that counts takes all the width it can get.
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var markDoneButton: some View {
        Button("Mark done", systemImage: "checkmark", intent: CompleteTaskIntent(fromSnippet: timer.taskID))
    }
}

private extension CompleteTaskIntent {
    /// The snippet has its own way back, so the chore doesn't have to stay in place for one.
    init(fromSnippet choreID: UUID) {
        self.init(taskIDString: choreID.uuidString, fromWidgetUndoable: false)
    }
}
#endif
