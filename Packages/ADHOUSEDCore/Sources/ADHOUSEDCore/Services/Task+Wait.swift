extension Task where Success == Void, Failure == Never {
    /// Waits until the task is done, but not longer than `limit`. The task itself goes on.
    func wait(atMost limit: Duration) async {
        let (end, signal) = AsyncStream<Void>.makeStream()
        let timer = Task {
            try? await Task<Never, Never>.sleep(for: limit)
            signal.finish()
        }
        Task {
            await value
            signal.finish()
        }
        for await _ in end {}
        timer.cancel()
    }
}
