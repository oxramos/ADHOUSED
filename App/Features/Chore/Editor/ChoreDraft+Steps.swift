import Foundation

/// Writing down how to go about a chore. The first step is kept apart, because it's what gets someone going.
extension ChoreDraft {
    /// The first step together with what comes after it, to replace them all at once or put them back.
    struct HowToStart: Equatable {
        var firstStep: String
        var steps: [Step]

        init(firstStep: String, steps: [Step]) {
            self.firstStep = firstStep
            self.steps = steps
        }

        init(_ texts: [String] = []) {
            self.init(firstStep: texts.first ?? "", steps: texts.dropFirst().map { Step(text: $0) })
        }
    }

    var howToStart: HowToStart {
        get {
            HowToStart(firstStep: firstStep, steps: steps)
        }
        set {
            firstStep = newValue.firstStep
            steps = newValue.steps
        }
    }

    /// Puts several lines where one step was: a pasted list, a step that was split with Return, or smaller steps.
    /// - Parameter id: The step, or `nil` for the first one.
    /// - Returns: The last step that was added.
    @discardableResult
    mutating func replaceStep(_ id: UUID?, with lines: [String]) -> UUID? {
        let texts = lines.map(\.withoutListMarker)
        guard let first = texts.first else { return nil }
        let following = texts.dropFirst().map { Step(text: $0) }
        if let id {
            guard let index = steps.firstIndex(where: { $0.id == id }) else { return nil }
            steps[index].text = first
            steps.insert(contentsOf: following, at: index + 1)
        } else {
            firstStep = first
            steps.insert(contentsOf: following, at: 0)
        }
        return following.last?.id
    }

    /// Swaps places with the step before (-1) or after (1). The second step can take the place of the first.
    mutating func moveStep(_ id: UUID, by offset: Int) {
        guard let index = steps.firstIndex(where: { $0.id == id }) else { return }
        if steps.indices.contains(index + offset) {
            steps.swapAt(index, index + offset)
        } else if index + offset < 0 {
            swap(&firstStep, &steps[index].text)
        }
    }
}

private extension String {
    /// Lists often come with bullets or numbers of their own.
    var withoutListMarker: String {
        replacing(#/^\s*(?:[-*•◦]|\d+[.)])\s+/#, with: "")
    }
}
