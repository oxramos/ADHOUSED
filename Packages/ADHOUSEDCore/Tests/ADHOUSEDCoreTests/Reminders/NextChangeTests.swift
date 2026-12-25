import Foundation
import Testing
@testable import ADHOUSEDCore

/// The app asks iOS to be woken up at this moment, so the Lock Screen and the badge are right without opening it.
@Suite("When the home changes by itself")
@MainActor
struct NextChangeTests {
    private let phone: TestPhone

    init() throws {
        phone = try .alone(with: ["Dishes", "Plants"])
    }

    private var nextChange: Date {
        get throws {
            try HomeForReminders(in: phone.context, now: TestTime.noon, calendar: TestTime.london).nextChange
        }
    }

    @Test("Chores become due when a new day begins")
    func newDay() throws {
        #expect(try nextChange == TestTime.date("2026-12-25 00:00"))
    }

    @Test("A chore that was put off until this evening comes back then")
    func thisEvening() throws {
        try phone.edit("Dishes") { $0.deferredUntilDate = TestTime.date("2026-12-24 18:00") }
        try phone.edit("Plants") { $0.pausedUntil = TestTime.date("2026-12-24 20:00") }
        #expect(try nextChange == TestTime.date("2026-12-24 18:00"))
    }

    @Test("What came back already doesn't count, and neither does what comes back after tomorrow begins")
    func passedAndFar() throws {
        try phone.edit("Dishes") { $0.deferredUntilDate = TestTime.date("2026-12-24 11:00") }
        try phone.edit("Plants") { $0.pausedUntil = TestTime.date("2026-12-26 09:00") }
        #expect(try nextChange == TestTime.date("2026-12-25 00:00"))
    }

    @Test("The end of a pause for the whole home counts too")
    func pausedHome() throws {
        try phone.home?.awayPauseUntil = TestTime.date("2026-12-24 15:00")
        #expect(try nextChange == TestTime.date("2026-12-24 15:00"))
    }
}
