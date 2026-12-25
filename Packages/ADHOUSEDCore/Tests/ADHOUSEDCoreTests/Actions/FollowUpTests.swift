import Testing
@testable import ADHOUSEDCore

/// App Intents wait for reminders to catch up before they return. The system may never answer, and then they have to
/// return anyway.
@Suite("Waiting for reminders to catch up")
struct FollowUpTests {
    @Test("Waits until the work is done")
    func finishes() async {
        let (gate, opener) = AsyncStream<Void>.makeStream()
        let isDone = Flag()
        let work = Task {
            for await _ in gate {}
            await isDone.raise()
        }
        opener.finish()
        await work.wait(atMost: .seconds(60))
        #expect(await isDone.isRaised)
    }

    @Test("Gives up on work that never ends")
    func givesUp() async {
        let (gate, opener) = AsyncStream<Void>.makeStream()
        let work = Task { for await _ in gate {} }
        let time = await ContinuousClock().measure { await work.wait(atMost: .milliseconds(20)) }
        #expect(time >= .milliseconds(20))
        #expect(!work.isCancelled)
        opener.finish()
    }
}

private actor Flag {
    private(set) var isRaised = false

    func raise() { isRaised = true }
}
