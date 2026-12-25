import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("The running timer")
@MainActor
struct FocusTimerControllerTests {
    private let start = TestTime.noon

    private func after(_ minutes: Double) -> Date {
        start.addingTimeInterval(.minutes(minutes))
    }

    @Test("It survives the app being closed, and is gone once it's stopped")
    func survivesRestart() throws {
        let phone = try TestPhone.alone(with: ["Wash the dishes"])
        let timer = FocusTimerController(defaults: phone.defaults)
        timer.start(try phone.find("Wash the dishes"), minutes: 10, now: start)
        timer.togglePause(now: after(4))

        let afterRestart = FocusTimerController(defaults: phone.defaults)
        #expect(afterRestart.session?.taskTitle == "Wash the dishes")
        #expect(afterRestart.session == timer.session)
        #expect(afterRestart.session?.remaining(at: after(60)) == .minutes(6))

        timer.cancel()
        #expect(FocusTimerController(defaults: phone.defaults).session == nil)
    }

    @Test("It picks up what a button on the Lock Screen changed")
    func reload() throws {
        let phone = try TestPhone.alone(with: ["Wash the dishes"])
        let app = FocusTimerController(defaults: phone.defaults)
        app.start(try phone.find("Wash the dishes"), minutes: 10, now: start)
        let elsewhere = FocusTimerController(defaults: phone.defaults)
        elsewhere.extend(byMinutes: 5, now: after(2))

        #expect(app.session?.plannedSeconds == .minutes(10))
        app.reload()
        #expect(app.session?.plannedSeconds == .minutes(15))
        elsewhere.cancel()
        app.reload()
        #expect(app.session == nil)
    }

    @Test("Finishing the chore ends its timer and says how long it took")
    func finishing() throws {
        let phone = try TestPhone.alone(with: ["Dust", "Wash the dishes"])
        let timer = FocusTimerController(defaults: phone.defaults)
        timer.start(try phone.find("Wash the dishes"), minutes: 10, now: start)

        #expect(timer.finish(choreID: try phone.find("Dust").id, now: after(7)) == nil)
        #expect(timer.session != nil)
        #expect(timer.finish(choreID: try phone.find("Wash the dishes").id, now: after(7)) == 7 * 60)
        #expect(timer.session == nil)
        #expect(timer.finish(choreID: try phone.find("Wash the dishes").id, now: after(8)) == nil)
    }

    @Test("One that was stopped by accident goes on as if nothing had happened")
    func restoring() throws {
        let phone = try TestPhone.alone(with: ["Wash the dishes"])
        let timer = FocusTimerController(defaults: phone.defaults)
        timer.start(try phone.find("Wash the dishes"), minutes: 10, now: start)
        timer.setLength(minutes: 20, now: after(4))
        let stopped = try #require(timer.session)
        timer.cancel()
        timer.restore(stopped)
        #expect(timer.session?.activeSeconds(at: after(6)) == 6 * 60)
        #expect(FocusTimerController(defaults: phone.defaults).session?.remaining(at: after(6)) == .minutes(14))
    }

    @Test("It follows a new name and new steps, and stops when its chore is archived or deleted")
    func keepingUp() throws {
        let phone = try TestPhone.alone(with: ["Dust", "Wash the dishes"])
        let timer = FocusTimerController(defaults: phone.defaults)
        timer.start(try phone.find("Wash the dishes"), minutes: 10, now: start)
        try phone.edit("Wash the dishes") { chore in
            chore.title = "Do the dishes"
            chore.microStepsText = "Fill the sink\nWash"
        }
        timer.reconcile(in: phone.context)
        #expect(timer.session?.taskTitle == "Do the dishes")
        #expect(timer.session?.steps == ["Fill the sink", "Wash"])
        #expect(FocusTimerController(defaults: phone.defaults).session?.taskTitle == "Do the dishes")

        try phone.edit("Do the dishes") { $0.isArchived = true }
        timer.reconcile(in: phone.context)
        #expect(timer.session == nil)

        timer.start(try phone.find("Dust"), minutes: 10, now: start)
        timer.reconcile(in: phone.context)
        #expect(timer.session != nil)
        try phone.delete("Dust")
        timer.reconcile(in: phone.context)
        #expect(timer.session == nil)
    }

    @Test("A chore's timer starts with how to begin, and is never longer than the chore")
    func suggestions() throws {
        let phone = try TestPhone.alone(with: ["Wash the dishes"])
        let chore = try phone.find("Wash the dishes")
        chore.firstStep = " Fill the sink "
        chore.microStepsText = "fill the sink\nWash\nDry"
        chore.estimatedMinutes = 3
        let timer = FocusTimerController(defaults: phone.defaults)
        timer.start(chore, now: start)
        #expect(timer.session?.steps == ["Fill the sink", "Wash", "Dry"])
        #expect(timer.session?.plannedSeconds == .minutes(3))

        chore.firstStep = ""
        #expect(chore.timerSteps == ["fill the sink", "Wash", "Dry"])
    }
}
