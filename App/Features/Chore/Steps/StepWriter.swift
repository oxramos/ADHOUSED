import ADHOUSEDCore
import FoundationModels

/// Breaks chores into small steps with Apple Intelligence. The model runs on this iPhone, so nothing about the
/// home leaves it.
@MainActor
enum StepWriter {
    /// Whether there's a model to ask, and whether it knows the person's language. Views can read this in their body
    /// and follow along when Apple Intelligence is turned on.
    static var isAvailable: Bool {
        #if DEBUG
        if DemoLaunch.hasStepWriter { return true }
        #endif
        let model = SystemLanguageModel.default
        return model.isAvailable && model.supportsLocale()
    }

    /// Takes a few seconds.
    /// - Returns: At least one step.
    static func steps(for request: SmallStepsRequest) async throws -> [String] {
        let steps = request.tidied(try await answer(to: request))
        guard !steps.isEmpty else { throw EmptyAnswer() }
        return steps
    }

    private static func answer(to request: SmallStepsRequest) async throws -> [String] {
        #if DEBUG
        if DemoLaunch.hasStepWriter { return try await DemoLaunch.writeSteps(for: request) }
        #endif
        let session = LanguageModelSession(instructions: SmallStepsRequest.instructions)
        return try await session.respond(to: request.prompt, generating: SmallSteps.self).content.steps
    }

    private struct EmptyAnswer: Error {}
}

/// What the model fills in.
@Generable(description: "How to go about a household chore")
struct SmallSteps {
    @Guide(description: "Short commands in the order they are done", .minimumCount(2), .maximumCount(5))
    var steps: [String]
}
