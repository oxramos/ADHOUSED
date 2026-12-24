import ADHOUSEDCore
import SwiftUI

/// The first small movement and what comes after it. The timer shows them one at a time.
struct EditorSteps: View {
    @Binding var draft: ChoreDraft
    var focus: FocusState<ChoreEditorField?>.Binding
    /// How the catalog starts a chore like this one.
    @State private var usualFirstStep: String?
    /// The part that Apple Intelligence is breaking into smaller steps at the moment.
    @State private var tooBig: TooBig?
    /// What it came up with last, and what was there before.
    @State private var suggestion: Suggestion?
    /// A step that was just added by hand. Its field has to be on screen before the keyboard can go there.
    @State private var newStepID: UUID?
    @Environment(\.adhousedTheme) private var theme

    /// What can be broken into smaller steps.
    private enum TooBig: Equatable {
        case wholeChore, firstStep
        case step(UUID)
    }

    private struct Suggestion {
        let part: TooBig
        let before: ChoreDraft.HowToStart
        let after: ChoreDraft.HowToStart
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Group {
                firstStepField
                ForEach(Array(draft.steps.enumerated()), id: \.element.id) { index, step in
                    row(for: step, at: index)
                }
                if hasFirstStep || !draft.steps.isEmpty {
                    Button("Add a step", systemImage: "plus", action: addStep)
                        .buttonStyle(.ad(.quiet, size: .small))
                }
            }
            .disabled(tooBig != nil)
            help
        }
        .padding(.horizontal, 16)
        .onChange(of: draft.title, initial: true) { _, title in
            let known = QuickAddParser.parse(title).firstStep
            usualFirstStep = known.isEmpty ? nil : known
        }
        .onChange(of: newStepID) { _, id in
            if let id { focus.wrappedValue = .step(id) }
        }
    }

    private var hasFirstStep: Bool { !draft.tidied.firstStep.isEmpty }

    // MARK: The first step

    private var firstStepField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Make the first step so small that it's easier to do than to put off.")
                .themeFont(.caption, in: theme)
                .foregroundStyle(theme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
            WrappingField("First step", text: $draft.firstStep, prompt: usualFirstStep ?? "Get the sponge") {
                goOn(from: nil)
            } onList: { lines in
                paste(lines, into: nil)
            }
            .themeFont(.body, in: theme)
            .submitLabel(.next)
            .focused(focus, equals: .firstStep)
            .adhousedInputField()
            if draft.firstStep.isEmpty {
                if let usualFirstStep {
                    Button("Use “\(usualFirstStep)”") { draft.firstStep = usualFirstStep }
                        .buttonStyle(.ad(.quiet, size: .small))
                }
            } else if canBreakDown, !draft.steps.isEmpty {
                Button("Make it smaller", systemImage: "scissors") { breakDown(.firstStep) }
                    .buttonStyle(.ad(.quiet, size: .small))
            }
        }
    }

    // MARK: The others

    private func row(for step: ChoreDraft.Step, at index: Int) -> some View {
        EditorStepRow(
            number: index + 2,
            isLast: index == draft.steps.count - 1,
            move: { offset in withAnimation(.snappy) { draft.moveStep(step.id, by: offset) } },
            breakDown: canBreakDown && !step.text.isEmpty ? { breakDown(.step(step.id)) } : nil,
            delete: { delete(step) }
        ) {
            WrappingField("Step \(index + 2)", text: text(of: step), prompt: "What comes next") {
                goOn(from: step.id)
            } onList: { lines in
                paste(lines, into: step.id)
            }
            .focused(focus, equals: .step(step.id))
        }
    }

    /// Looked up by id, because a field that is on its way out may still ask for a step that's gone.
    private func text(of step: ChoreDraft.Step) -> Binding<String> {
        Binding {
            draft.steps.first { $0.id == step.id }?.text ?? ""
        } set: { newText in
            guard let index = draft.steps.firstIndex(where: { $0.id == step.id }) else { return }
            draft.steps[index].text = newText
        }
    }

    /// Return goes to the next step and adds one after the last. On an empty step it means that's all.
    /// - Parameter id: The step it was pressed in, or `nil` for the first one.
    private func goOn(from id: UUID?) {
        let index = draft.steps.firstIndex { $0.id == id }
        let next = index.map { $0 + 1 } ?? 0
        if (index.map { draft.steps[$0].text } ?? draft.firstStep).isEmpty {
            focus.wrappedValue = nil
        } else if draft.steps.indices.contains(next) {
            focus.wrappedValue = .step(draft.steps[next].id)
        } else {
            addStep()
        }
    }

    private func addStep() {
        let step = ChoreDraft.Step(text: "")
        withAnimation(.snappy) { draft.steps.append(step) }
        newStepID = step.id
    }

    private func paste(_ lines: [String], into id: UUID?) {
        withAnimation(.snappy) { newStepID = draft.replaceStep(id, with: lines) }
    }

    private func delete(_ step: ChoreDraft.Step) {
        withAnimation(.snappy) { draft.steps.removeAll { $0.id == step.id } }
    }

    // MARK: Smaller steps

    private var canBreakDown: Bool { draft.hasTitle && StepWriter.isAvailable }

    @ViewBuilder
    private var help: some View {
        if let tooBig {
            WritingSteps(request: request(for: tooBig)) { steps in
                use(steps, for: tooBig)
            } onStop: {
                withAnimation(.snappy) { self.tooBig = nil }
            }
        } else if let suggestion, suggestion.after == draft.howToStart {
            SuggestedStepsNote {
                draft.howToStart = suggestion.before
                breakDown(suggestion.part)
            } onUndo: {
                withAnimation(.snappy) { draft.howToStart = suggestion.before }
            }
        } else if draft.tidied.steps.isEmpty, canBreakDown {
            Button(
                hasFirstStep ? "Suggest what comes next" : "Break it into small steps",
                systemImage: "sparkles"
            ) {
                breakDown(.wholeChore)
            }
            .buttonStyle(.ad(.secondary, size: .small))
        }
    }

    private func request(for part: TooBig) -> SmallStepsRequest {
        let chore = draft.tidied
        let step: String? = switch part {
        case .wholeChore: nil
        case .firstStep: chore.firstStep
        case .step(let id): chore.steps.first { $0.id == id }?.text
        }
        return SmallStepsRequest(
            chore: chore.title,
            room: chore.room,
            firstStep: step == nil ? chore.firstStep : "",
            stepTooBig: step
        )
    }

    private func breakDown(_ part: TooBig) {
        focus.wrappedValue = nil
        withAnimation(.snappy) { tooBig = part }
    }

    private func use(_ steps: [String], for part: TooBig) {
        let before = draft.howToStart
        withAnimation(.snappy) {
            tooBig = nil
            switch part {
            case .wholeChore where hasFirstStep: draft.steps = steps.map { ChoreDraft.Step(text: $0) }
            case .wholeChore: draft.howToStart = ChoreDraft.HowToStart(steps)
            case .firstStep: draft.replaceStep(nil, with: steps)
            case .step(let id): draft.replaceStep(id, with: steps)
            }
            suggestion = Suggestion(part: part, before: before, after: draft.howToStart)
        }
        AccessibilityNotification.Announcement("\(steps.count) steps added", interrupts: false).post()
    }
}
