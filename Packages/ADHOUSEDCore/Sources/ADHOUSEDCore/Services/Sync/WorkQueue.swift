/// Does one thing at a time, in the order asked for.
///
/// Two syncs at once would compare the home with each other's unfinished work, and so would a sync while someone joins
/// or leaves a home.
@MainActor
final class WorkQueue {
    private var cancellations: [() -> Void] = []
    /// Finishes along with the work that was added last.
    private var end: Task<Void, Never>?

    /// Work must not add more work and wait for it, because that would never get its turn.
    @discardableResult
    func add<Value: Sendable>(_ work: @escaping @MainActor () async throws -> Value) -> Task<Value, any Error> {
        let previous = end
        let task = Task {
            await previous?.value
            defer { cancellations.removeFirst() }
            try Task.checkCancellation()
            return try await work()
        }
        cancellations.append(task.cancel)
        end = Task { _ = await task.result }
        return task
    }

    /// Stops the work that's going on and drops everything behind it. Work added later still waits until it's really
    /// over.
    func cancelAll() {
        cancellations.forEach { $0() }
    }
}
