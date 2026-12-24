import ADHOUSEDCore
import SwiftUI

/// The first small movement and what comes after it. The timer shows them one at a time.
struct EditorSteps: View {
    @Binding var draft: ChoreDraft
    var focus: FocusState<ChoreEditorField?>.Binding
    /// How the catalog starts a chore like this one.
    @State private var suggestion: String?
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            firstStepField
            ForEach(Array(draft.steps.enumerated()), id: \.element.id) { index, step in
                EditorStepRow(
                    number: index + 2,
                    isLast: index == draft.steps.count - 1,
                    move: { offset in withAnimation(.snappy) { draft.moveStep(step.id, by: offset) } },
                    delete: { delete(step) }
                ) {
                    WrappingField("Step \(index + 2)", text: text(of: step), prompt: "What comes next") {
                        goOn(from: step.id)
                    } onList: { lines in
                        withAnimation(.snappy) { draft.replaceStep(step.id, with: lines) }
                    }
                    .focused(focus, equals: .step(step.id))
                }
            }
            if !draft.firstStep.isEmpty || !draft.steps.isEmpty {
                Button("Add a step", systemImage: "plus", action: addStep)
                    .buttonStyle(.ad(.quiet, size: .small))
            }
        }
        .padding(.horizontal, 16)
        .onChange(of: draft.title, initial: true) { _, title in
            let known = QuickAddParser.parse(title).firstStep
            suggestion = known.isEmpty ? nil : known
        }
        .onChange(of: draft.steps.map(\.id)) { old, new in
            // A field has to be on screen before the keyboard can go there.
            if let added = new.last(where: { !old.contains($0) }) { focus.wrappedValue = .step(added) }
        }
    }

    // MARK: The first step

    private var firstStepField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Make the first step so small that it's easier to do than to put off.")
                .themeFont(.caption, in: theme)
                .foregroundStyle(theme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
            WrappingField("First step", text: $draft.firstStep, prompt: suggestion ?? "Get the sponge") {
                goOn(from: nil)
            } onList: { lines in
                withAnimation(.snappy) { draft.replaceStep(nil, with: lines) }
            }
            .themeFont(.body, in: theme)
            .submitLabel(.next)
            .focused(focus, equals: .firstStep)
            .adhousedInputField()
            if let suggestion, draft.firstStep.isEmpty {
                Button("Use “\(suggestion)”") { draft.firstStep = suggestion }
                    .buttonStyle(.ad(.quiet, size: .small))
            }
        }
    }

    // MARK: The others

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
        withAnimation(.snappy) { draft.steps.append(ChoreDraft.Step(text: "")) }
    }

    private func delete(_ step: ChoreDraft.Step) {
        withAnimation(.snappy) { draft.steps.removeAll { $0.id == step.id } }
    }
}

/// A step after the first, with its number and a menu to move or delete it.
private struct EditorStepRow<Field: View>: View {
    let number: Int
    let isLast: Bool
    /// Moves the step up (-1) or down (1).
    let move: (Int) -> Void
    let delete: () -> Void
    @ViewBuilder let field: Field
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    numeral
                    Spacer(minLength: 0)
                    menu
                }
                styledField
            }
        } else {
            HStack(spacing: 8) {
                numeral
                styledField
                menu
            }
        }
    }

    private var numeral: some View {
        Text("\(number)")
            .themeFont(.bodyStrong, in: theme)
            .foregroundStyle(theme.accentInk)
            .monospacedDigit()
            .accessibilityHidden(true)
    }

    private var styledField: some View {
        field
            .themeFont(.body, in: theme)
            .submitLabel(.next)
            .adhousedInputField()
    }

    private var menu: some View {
        MoreMenu("Options for step \(number)") {
            Button("Move up", systemImage: "arrow.up") { move(-1) }
            if !isLast {
                Button("Move down", systemImage: "arrow.down") { move(1) }
            }
            Button("Delete", systemImage: "trash", role: .destructive, action: delete)
        }
    }
}
