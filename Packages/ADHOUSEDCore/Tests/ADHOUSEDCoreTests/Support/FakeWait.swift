import Foundation

/// Stands in for waiting, so tests decide when it's over.
@MainActor
final class FakeWait {
    /// How long everyone wanted to wait, in the order they asked.
    private(set) var lengths: [TimeInterval] = []
    /// Waits up to this long are over right away.
    var skips: TimeInterval = 10
    private var waiting: [CheckedContinuation<Void, Never>] = []

    var isWaiting: Bool { !waiting.isEmpty }

    func wait(_ seconds: TimeInterval) async throws {
        lengths.append(seconds)
        if seconds > skips { await withCheckedContinuation { waiting.append($0) } }
        try Task.checkCancellation()
    }

    func end() {
        let due = waiting
        waiting = []
        due.forEach { $0.resume() }
    }
}
