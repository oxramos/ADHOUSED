/// Makes changes to Live Activities one at a time. Two at once could reach the Lock Screen in either order, and then a
/// chore that was just finished might come back.
///
/// Waiting for one change also means having waited for those before it. App Intents count on that, because the system
/// may suspend the app as soon as they return.
@MainActor
enum LockScreenQueue {
    private static let queue = WorkQueue()
    /// If the system never answers, the changes after that still get their turn.
    private static let longestWait: Duration = .seconds(5)

    /// Returns once the change has been made. It must not call `run` itself, because that would never get its turn.
    static func run(_ change: @escaping @MainActor () async -> Void) async {
        _ = await queue.add { await Task { await change() }.wait(atMost: longestWait) }.result
    }
}
