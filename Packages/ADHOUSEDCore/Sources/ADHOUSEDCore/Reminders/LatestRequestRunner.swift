/// Runs one pass of work at a time. Requests that come in while a pass is running share the next one, which uses the
/// latest of them. Everyone waits for a pass that started after they asked, so nobody goes on with an older result.
@MainActor
final class LatestRequestRunner<Request> {
    /// A pass that gets no answer from the system must not hold up the next one forever.
    private static var longestWait: Duration { .seconds(30) }

    private let work: @MainActor (Request) async -> Void
    private var latest: Request?
    /// Asked for but not started yet.
    private var upcoming: Task<Void, Never>?
    private var last: Task<Void, Never>?

    init(work: @escaping @MainActor (Request) async -> Void) {
        self.work = work
    }

    func run(_ request: Request) async {
        latest = request
        await (upcoming ?? scheduleNextPass()).value
    }

    private func scheduleNextPass() -> Task<Void, Never> {
        let previous = last
        let pass = Task {
            await previous?.wait(atMost: Self.longestWait)
            upcoming = nil
            guard let request = latest else { return }
            latest = nil
            await work(request)
        }
        upcoming = pass
        last = pass
        return pass
    }
}
