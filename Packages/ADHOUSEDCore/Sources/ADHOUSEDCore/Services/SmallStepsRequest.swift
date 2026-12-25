import Foundation

/// A chore, or one step of it, to be broken into steps small enough to just begin with.
///
/// This holds the words for the language model and tidies up what comes back. Asking the model is up to the app.
public struct SmallStepsRequest: Equatable, Sendable {
    public var chore: String
    public var room: RoomCategory
    /// How someone already decided to begin. The new steps carry on from there.
    public var firstStep: String
    /// The one step that's still too big, or `nil` to break down the whole chore.
    public var stepTooBig: String?

    public init(chore: String, room: RoomCategory, firstStep: String = "", stepTooBig: String? = nil) {
        self.chore = chore
        self.room = room
        self.firstStep = firstStep
        self.stepTooBig = stepTooBig
    }

    /// More steps than this are a list to read instead of something to do.
    private var mostSteps: Int { stepTooBig == nil ? 5 : 3 }

    // MARK: Asking

    public static let instructions = """
        You help someone begin a household chore that is hard to start. You write the steps.
        Begin with one tiny action that takes less than a minute, like getting one thing out.
        Write every step as a short command of two to eight words, like "Put the cups in the top rack".
        Keep the steps in the order they are done.
        Only use things most homes have. Do not name cleaning chemicals, and never mix them.
        Write in the language of the chore.
        """

    public var prompt: String {
        if let stepTooBig {
            return """
                Break one step of a chore into two or three smaller steps.
                The chore: \(chore)
                The step: \(stepTooBig)
                """
        }
        var lines = ["Break this chore into three to five small steps: \(chore)"]
        if room != .general { lines.append("The room: \(room.title)") }
        if !firstStep.isEmpty {
            lines.append("The first step is already decided: \(firstStep). Write only what comes after it.")
        }
        return lines.joined(separator: "\n")
    }

    // MARK: Answers

    /// Takes off numbers, bullets and full stops, and leaves out empty lines and what was there already.
    public func tidied(_ answer: [String]) -> [String] {
        var known: Set = ["", firstStep.asStep.lowercased()]
        let steps = answer.map(\.asStep).filter { known.insert($0.lowercased()).inserted }
        return Array(steps.prefix(mostSteps))
    }
}

private extension String {
    /// "- get the sponge." becomes "Get the sponge".
    var asStep: String {
        let text = replacing(#/^\s*(?:[-*•◦]|\d+[.)])\s+/#, with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
        return text.prefix(1).uppercased() + text.dropFirst()
    }
}
