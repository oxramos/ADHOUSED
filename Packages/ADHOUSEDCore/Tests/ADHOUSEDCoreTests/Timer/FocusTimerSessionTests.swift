import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("How a timer counts")
struct FocusTimerSessionTests {
    private let start = TestTime.noon

    private func timer(minutes: Int = 10, steps: [String] = []) -> FocusTimerSession {
        FocusTimerSession(
            taskID: UUID(),
            taskTitle: "Wash the dishes",
            iconSymbol: "fork.knife",
            room: .kitchen,
            steps: steps,
            minutes: minutes,
            startedAt: start
        )
    }

    private func after(_ minutes: Double) -> Date {
        start.addingTimeInterval(.minutes(minutes))
    }

    @Test("It counts down to zero and stays there")
    func countingDown() {
        let timer = timer()
        #expect(timer.remaining(at: start) == .minutes(10))
        #expect(timer.fractionRemaining(at: start) == 1)
        #expect(timer.remaining(at: after(4)) == .minutes(6))
        #expect(timer.fractionRemaining(at: after(4)) == 0.6)
        #expect(!timer.isTimeUp(at: after(9.9)))
        #expect(timer.isTimeUp(at: after(10)))
        #expect(timer.remaining(at: after(12)) == 0)
        #expect(timer.fractionRemaining(at: after(12)) == 0)
    }

    @Test("A paused timer stands still, and goes on where it stopped")
    func pausing() {
        var timer = timer()
        timer.pause(at: after(4))
        #expect(timer.isPaused)
        #expect(timer.remaining(at: after(30)) == .minutes(6))
        #expect(timer.activeSeconds(at: after(30)) == 4 * 60)

        timer.resume(at: after(30))
        #expect(!timer.isPaused)
        #expect(timer.remaining(at: after(31)) == .minutes(5))
        #expect(timer.endsAt == after(36))
        #expect(timer.activeSeconds(at: after(31)) == 5 * 60)
    }

    @Test("Pausing or resuming twice changes nothing")
    func twice() {
        var timer = timer()
        timer.resume(at: after(2))
        #expect(timer.endsAt == after(10))
        timer.pause(at: after(4))
        timer.pause(at: after(8))
        #expect(timer.remaining(at: after(8)) == .minutes(6))
        timer.resume(at: after(10))
        timer.resume(at: after(12))
        #expect(timer.endsAt == after(16))
    }

    @Test("Added time makes the countdown longer")
    func addingTime() {
        var timer = timer()
        timer.extend(byMinutes: 5, at: after(4))
        #expect(timer.remaining(at: after(4)) == .minutes(11))
        #expect(timer.plannedSeconds == .minutes(15))
        #expect(timer.countdownInterval == start...after(15))
    }

    @Test("Time added after zero starts a new countdown, and the work before it still counts")
    func addingTimeAfterZero() {
        var timer = timer()
        timer.extend(byMinutes: 5, at: after(12))
        #expect(timer.remaining(at: after(12)) == .minutes(5))
        #expect(timer.fractionRemaining(at: after(12)) == 1)
        #expect(timer.countdownInterval == after(12)...after(17))
        #expect(timer.activeSeconds(at: after(17)) == 17 * 60)
    }

    @Test("Adding time to a paused timer starts it again")
    func addingTimeWhilePaused() {
        var early = timer()
        early.pause(at: after(4))
        early.extend(byMinutes: 5, at: after(20))
        #expect(!early.isPaused)
        #expect(early.remaining(at: after(20)) == .minutes(11))
        #expect(early.activeSeconds(at: after(20)) == 4 * 60)

        var pastZero = timer()
        pastZero.pause(at: after(12))
        pastZero.extend(byMinutes: 5, at: after(20))
        #expect(pastZero.remaining(at: after(20)) == .minutes(5))
        #expect(pastZero.activeSeconds(at: after(20)) == 12 * 60)
    }

    @Test("Another length keeps the time that has run already")
    func changingLength() {
        var timer = timer()
        timer.setLength(minutes: 15, at: after(4))
        #expect(timer.remaining(at: after(4)) == .minutes(11))
        #expect(timer.plannedSeconds == .minutes(15))
        timer.setLength(minutes: 5, at: after(4))
        #expect(timer.remaining(at: after(4)) == .minutes(1))
        #expect(timer.countdownInterval == start...after(5))
        #expect(timer.activeSeconds(at: after(4)) == 4 * 60)
    }

    @Test("A length that's over already starts from now")
    func changingToLessThanSpent() {
        var timer = timer()
        timer.setLength(minutes: 5, at: after(7))
        #expect(timer.remaining(at: after(7)) == .minutes(5))
        #expect(timer.fractionRemaining(at: after(7)) == 1)
        #expect(timer.activeSeconds(at: after(12)) == 12 * 60)
    }

    @Test("A paused timer takes another length and stays paused")
    func changingLengthWhilePaused() {
        var timer = timer()
        timer.pause(at: after(4))
        timer.setLength(minutes: 20, at: after(9))
        #expect(timer.isPaused)
        #expect(timer.remaining(at: after(30)) == .minutes(16))
        timer.resume(at: after(30))
        #expect(timer.endsAt == after(46))
    }

    @Test("Work past zero counts too, unless nobody came back to the timer")
    func workingLonger() {
        var timer = timer()
        #expect(timer.activeSeconds(at: after(25)) == 25 * 60)
        #expect(timer.activeSeconds(at: after(180)) == 10 * 60)
        timer.pause(at: after(25))
        #expect(timer.activeSeconds(at: after(180)) == 25 * 60)
    }

    @Test("A clock that was set back never gives negative time")
    func clockSetBack() {
        var timer = timer()
        #expect(timer.activeSeconds(at: after(-30)) == 0)
        timer.pause(at: after(4))
        timer.resume(at: after(-30))
        #expect(timer.remaining(at: after(-30)) == .minutes(6))
        #expect(timer.activeSeconds(at: after(-24)) >= 0)
    }

    @Test("The next step is the first one that isn't ticked off")
    func steps() {
        var timer = timer(steps: ["Fill the sink", "Wash", "Dry"])
        #expect(timer.nextStep == "Fill the sink")
        timer.toggleStep(at: 1)
        timer.toggleStep(at: 0)
        #expect(timer.nextStep == "Dry")
        timer.toggleStep(at: 0)
        timer.toggleStep(at: 7)
        #expect(timer.nextStep == "Fill the sink")
        timer.toggleStep(at: 0)
        timer.toggleStep(at: 2)
        #expect(timer.nextStep == nil)
    }

    @Test("When the steps are edited, the ones that were ticked off stay that way")
    func editingSteps() {
        var timer = timer(steps: ["Fill the sink", "Wash", "Dry", "Wash"])
        timer.toggleStep(at: 2)
        timer.toggleStep(at: 1)
        timer.replaceSteps(with: ["Wash", "Rinse", "Wash", "Dry"])
        #expect(timer.finishedStepIndexes == [0, 3])
        #expect(timer.nextStep == "Rinse")
        timer.replaceSteps(with: [])
        #expect(timer.finishedStepIndexes.isEmpty)
        #expect(timer.nextStep == nil)
    }

    @Test("A stored timer comes back exactly as it was")
    func storing() throws {
        var timer = timer(steps: ["Fill the sink", "Wash"])
        timer.toggleStep(at: 0)
        timer.pause(at: after(3))
        timer.resume(at: after(5))
        timer.pause(at: after(6))
        let restored = try JSONDecoder().decode(FocusTimerSession.self, from: JSONEncoder().encode(timer))
        #expect(restored == timer)
        #expect(restored.activeSeconds(at: after(60)) == 4 * 60)
    }

    @Test("The clock rounds up, so a new timer starts at its full length", arguments: [
        (300, "5:00"), (299.2, "5:00"), (245, "4:05"), (0.4, "0:01"), (0, "0:00"), (-5, "0:00"), (3845, "1:04:05")
    ])
    func clock(seconds: TimeInterval, text: String) {
        #expect(FocusTimerFormat.clock(seconds) == text)
    }

    @Test("Minutes in words")
    func minutes() {
        #expect(FocusTimerFormat.minutes(1) == "1 minute")
        #expect(FocusTimerFormat.minutes(12) == "12 minutes")
    }
}
