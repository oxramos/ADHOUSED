import Foundation

/// Writing down how to go about a chore. The first step is kept apart, because it's what gets someone going.
extension ChoreDraft {
    /// Puts several lines where one step was: a pasted list, or a step that was split with Return.
    /// - Parameter id: The step, or `nil` for the first one.
    mutating func replaceStep(_ id: UUID?, with lines: [String]) {
        let texts = lines.map(\.withoutListMarker)
        guard let first = texts.first else { return }
        let following = texts.dropFirst().map { Step(text: $0) }
        if let id {
            guard let index = steps.firstIndex(where: { $0.id == id }) else { return }
            steps[index].text = first
            steps.insert(contentsOf: following, at: index + 1)
        } else {
            firstStep = first
            steps.insert(contentsOf: following, at: 0)
        }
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
