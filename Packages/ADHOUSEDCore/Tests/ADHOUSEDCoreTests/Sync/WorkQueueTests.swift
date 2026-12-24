import Testing
@testable import ADHOUSEDCore

@Suite("Work queue")
@MainActor
struct WorkQueueTests {
    private let queue = WorkQueue()

    @Test("Work happens one at a time and in order")
    func order() async throws {
        var events: [String] = []
        for name in ["first", "second", "third"] {
            queue.add {
                events.append("\(name) starts")
                await Task.yield()
                events.append("\(name) ends")
            }
        }
        try await queue.add {}.value
        #expect(events == [
            "first starts", "first ends", "second starts", "second ends", "third starts", "third ends"
        ])
    }

    @Test("When something fails, whatever comes next still gets its turn")
    func failure() async throws {
        let failing = queue.add { throw CloudSyncError.offline }
        let next = queue.add { "done" }
        await #expect(throws: CloudSyncError.offline) { try await failing.value }
        #expect(try await next.value == "done")
    }

    @Test("Cancelling ends what's going on before new work starts")
    func cancelling() async throws {
        var events: [String] = []
        let running = queue.add {
            events.append("running")
            while !Task.isCancelled { await Task.yield() }
            events.append("cleaned up")
            try Task.checkCancellation()
        }
        let waiting = queue.add { events.append("never") }
        try await eventually { !events.isEmpty }
        queue.cancelAll()
        try await queue.add { events.append("new") }.value

        #expect(events == ["running", "cleaned up", "new"])
        await #expect(throws: CancellationError.self) { try await running.value }
        await #expect(throws: CancellationError.self) { try await waiting.value }
    }
}
