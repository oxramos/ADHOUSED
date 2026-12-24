import Foundation
import SwiftData
import Testing
@testable import ADHOUSEDCore

@Suite("Putting a chore off")
@MainActor
struct PostponingTests {
    private let phone: TestPhone
    private let dishes: ChoreTask
    private let alex: UUID
    private let noon = TestTime.noon
    private let calendar = TestTime.london

    init() throws {
        phone = try .alone(with: ["Dishes"])
        dishes = try phone.find("Dishes")
        alex = try #require(try phone.people.first?.id)
    }

    private var postponements: [DeferralEvent] {
        get throws { try phone.context.fetch(FetchDescriptor<DeferralEvent>(sortBy: [SortDescriptor(\.deferredAt)])) }
    }

    private func notToday(at time: Date = TestTime.noon, because reason: String = "Not enough time") throws {
        try phone.act(at: time) { context, now in
            try TaskActionService.deferTaskToTomorrow(
                taskID: dishes.id,
                reasonTag: reason,
                byMemberID: alex,
                in: context,
                now: now,
                calendar: calendar
            )
        }
    }

    private func isDue(at time: Date = TestTime.noon) -> Bool {
        FreshnessCalculator.snapshot(for: dishes, now: time, calendar: calendar).isActionableToday
    }

    // MARK: When it comes back

    /// Everyone is awake from 8:30 to 21:00.
    private func returnDate(_ preset: TaskActionService.SnoozePreset, from now: String) -> Date {
        TaskActionService.resolveSnoozeDate(
            preset,
            household: Household(awakeStartMinutes: 8 * 60 + 30, awakeEndMinutes: 21 * 60),
            now: TestTime.date(now),
            calendar: calendar
        )
    }

    @Test("On a Wednesday morning", arguments: zip(TaskActionService.SnoozePreset.allCases, [
        "2026-11-18 13:00", "2026-11-18 18:00", "2026-11-19 08:30", "2026-11-21 08:30", "2026-11-23 08:30"
    ]))
    func wednesday(preset: TaskActionService.SnoozePreset, expected: String) {
        #expect(returnDate(preset, from: "2026-11-18 11:00") == TestTime.date(expected))
    }

    @Test("Late in the evening, everything soon means tomorrow morning", arguments: [
        TaskActionService.SnoozePreset.inTwoHours, .thisEvening, .tomorrowMorning
    ])
    func lateEvening(preset: TaskActionService.SnoozePreset) {
        #expect(returnDate(preset, from: "2026-11-18 20:00") == TestTime.date("2026-11-19 08:30"))
    }

    @Test("After midnight, tomorrow is still a night's sleep away")
    func afterMidnight() {
        #expect(returnDate(.inTwoHours, from: "2026-11-19 00:30") == TestTime.date("2026-11-19 08:30"))
        #expect(returnDate(.tomorrowMorning, from: "2026-11-19 00:30") == TestTime.date("2026-11-20 08:30"))
    }

    @Test("The weekend is today's morning if it's still to come, or else the next one", arguments: zip(
        ["2026-11-21 07:00", "2026-11-21 12:00", "2026-11-22 12:00"],
        ["2026-11-21 08:30", "2026-11-22 08:30", "2026-11-28 08:30"]
    ))
    func weekend(now: String, expected: String) {
        #expect(returnDate(.thisWeekend, from: now) == TestTime.date(expected))
    }

    @Test("On a Monday, next week is a week away")
    func nextWeek() {
        #expect(returnDate(.nextWeek, from: "2026-11-23 07:00") == TestTime.date("2026-11-30 08:30"))
    }

    // MARK: Not today

    @Test("A chore put off until tomorrow is gone for the day, and that is counted")
    func notTodayHidesIt() throws {
        #expect(isDue())
        try notToday()
        #expect(!isDue())
        #expect(isDue(at: TestTime.date("2026-12-25 08:30")))
        #expect(dishes.deferralCount == 1)
        #expect(try postponements.map(\.reasonTag) == ["Not enough time"])
        #expect(try postponements.map(\.deferredByMemberID) == [alex])

        try notToday(at: noon.addingTimeInterval(.days(1)))
        #expect(dishes.deferralCount == 2)
        #expect(try postponements.count == 2)
    }

    @Test("Skipping counts as taken care of, but nobody did it")
    func skipping() throws {
        let lastWeek = noon.addingTimeInterval(-.days(7))
        try phone.edit("Dishes", at: noon.addingTimeInterval(-.hours(1))) { chore in
            chore.scheduleMode = .fixedCalendar
            chore.fixedWeekdays = [5]
            chore.lastCompletedAt = lastWeek
            chore.deferralCount = 1
        }
        #expect(isDue())
        try phone.act { try TaskActionService.skipCurrentOccurrence(taskID: dishes.id, in: $0, now: $1) }
        #expect(!isDue())
        #expect(isDue(at: noon.addingTimeInterval(.days(7))))
        #expect(dishes.lastCompletedAt == lastWeek)
        #expect(dishes.totalCompletionsCount == 0)
        #expect(dishes.deferralCount == 0)
        #expect(try phone.completions.isEmpty)
    }

    // MARK: Pausing

    @Test("A chore can leave the list until a date, and come back early")
    func pausing() throws {
        let nextMonth = TestTime.date("2027-01-20 08:30")
        try phone.act { try TaskActionService.pauseSingleTaskUntil(taskID: dishes.id, resumeDate: nextMonth, in: $0, now: $1) }
        #expect(!isDue(at: TestTime.date("2027-01-19 12:00")))
        #expect(isDue(at: nextMonth))
        #expect(dishes.deferralCount == 0)

        try phone.act { try TaskActionService.pauseSingleTaskUntil(taskID: dishes.id, resumeDate: nil, in: $0, now: $1) }
        #expect(isDue())
    }

    @Test("Reminders can wait for one chore or for the whole home")
    func quiet() throws {
        try phone.act { context, now in
            try TaskActionService.pauseReminders(
                scope: .singleTask(dishes.id),
                durationMinutes: 60,
                in: context,
                now: now
            )
            try TaskActionService.pauseReminders(scope: .entireHousehold, durationMinutes: 120, in: context, now: now)
        }
        #expect(dishes.isTaskPaused(at: noon.addingTimeInterval(.minutes(59))))
        #expect(!dishes.isTaskPaused(at: noon.addingTimeInterval(.minutes(60))))
        #expect(try phone.home?.awayPauseUntil == noon.addingTimeInterval(.hours(2)))
    }

    @Test("A chore that's put away keeps its history and can be brought back")
    func archiving() throws {
        try phone.finish("Dishes", by: alex, at: noon.addingTimeInterval(-.days(8)))
        try phone.act { try TaskActionService.setArchived(true, taskID: dishes.id, in: $0, now: $1) }
        #expect(dishes.isArchived)
        #expect(try phone.completions.count == 1)
        try phone.act { try TaskActionService.setArchived(false, taskID: dishes.id, in: $0, now: $1) }
        #expect(!dishes.isArchived)
        #expect(isDue())
    }

    // MARK: Taking it back

    @Test("Taking it back restores the dates, the count and who had taken the chore")
    func restoring() throws {
        try notToday(at: noon.addingTimeInterval(-.days(3)))
        try phone.edit("Dishes", at: noon.addingTimeInterval(-.days(2))) { chore in
            chore.clearPostponement()
            chore.deferralCount = 1
            chore.freshnessAnchorDate = noon.addingTimeInterval(-.days(9))
            chore.claimedByMemberID = alex
            chore.claimedExpiresAt = noon.addingTimeInterval(.days(2))
        }
        let before = TaskActionService.ScheduleSnapshot(of: dishes, takenAt: noon)

        try notToday()
        try phone.act(at: noon.addingTimeInterval(5)) { context, now in
            try TaskActionService.skipCurrentOccurrence(taskID: dishes.id, in: context, now: now)
        }
        let lastEdit = dishes.updatedAt
        try phone.act(at: noon.addingTimeInterval(10)) { try TaskActionService.restoreSchedule(before, in: $0, now: $1) }

        #expect(dishes.deferredUntilDate == nil)
        #expect(dishes.pausedUntil == nil)
        #expect(dishes.deferralCount == 1)
        #expect(dishes.freshnessAnchorDate == noon.addingTimeInterval(-.days(9)))
        #expect(dishes.claimedByMemberID == alex)
        #expect(dishes.claimedExpiresAt == noon.addingTimeInterval(.days(2)))
        #expect(dishes.updatedAt > lastEdit)
        // Only the postponement that was taken back leaves the history.
        #expect(try postponements.map(\.deferredAt) == [noon.addingTimeInterval(-.days(3))])
    }

    @Test("Edits made since stay when it's taken back")
    func restoringKeepsEdits() throws {
        let before = TaskActionService.ScheduleSnapshot(of: dishes, takenAt: noon)
        try notToday()
        try phone.edit("Dishes", at: noon.addingTimeInterval(5)) { $0.estimatedMinutes = 25 }
        try phone.act(at: noon.addingTimeInterval(10)) { try TaskActionService.restoreSchedule(before, in: $0, now: $1) }
        #expect(dishes.estimatedMinutes == 25)
        #expect(isDue())
    }

    @Test("Nothing happens to a chore that's gone")
    func missingChore() throws {
        try phone.act { context, now in
            try TaskActionService.snoozeTask(taskID: UUID(), preset: .nextWeek, in: context, now: now)
            try TaskActionService.skipCurrentOccurrence(taskID: UUID(), in: context, now: now)
        }
        #expect(try postponements.isEmpty)
        #expect(isDue())
    }
}
