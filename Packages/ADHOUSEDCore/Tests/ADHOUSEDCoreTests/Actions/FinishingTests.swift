import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Finishing chores")
@MainActor
struct FinishingTests {
    private let phone: TestPhone
    private let dishes: ChoreTask
    private let alex: UUID
    private let sam: UUID
    private let noon = TestTime.noon

    init() throws {
        phone = try .alone(with: ["Dishes"])
        dishes = try phone.find("Dishes")
        let people = try phone.people.map(\.id)
        (alex, sam) = (people[0], people[1])
    }

    @discardableResult
    private func finishFromWidget(at time: Date) throws -> CompletionRecord? {
        try phone.act(at: time) { context, now in
            try TaskActionService.completeTask(
                taskID: dishes.id,
                byMemberID: alex,
                enableWidgetUndoWindow: true,
                in: context,
                now: now
            )
        }
    }

    @Test("A finished chore knows who did it and when, and isn't due anymore")
    func finished() throws {
        let completion = try phone.finish("Dishes", by: sam)
        #expect(completion?.completedAt == noon)
        #expect(completion?.completedByMemberID == sam)
        #expect(dishes.lastCompletedAt == noon)
        #expect(dishes.lastCompletedByMemberID == sam)
        #expect(dishes.totalCompletionsCount == 1)
        let snapshot = FreshnessCalculator.snapshot(for: dishes, now: noon, calendar: TestTime.london)
        #expect(!snapshot.isActionableToday)
        #expect(snapshot.stage == .fresh)
    }

    @Test("Finishing forgets that a chore was put off or taken, and undoing that brings it all back")
    func postponementComesBack() throws {
        let tomorrow = noon.addingTimeInterval(.hours(20))
        try phone.edit("Dishes", at: noon.addingTimeInterval(-.hours(1))) { chore in
            chore.deferredUntilDate = tomorrow
            chore.pausedUntil = tomorrow
            chore.deferralCount = 4
            chore.claimedByMemberID = sam
            chore.claimedExpiresAt = noon.addingTimeInterval(.days(3))
            chore.freshnessAnchorDate = noon.addingTimeInterval(-.days(2))
        }

        try phone.finish("Dishes", by: alex)
        #expect(dishes.deferredUntilDate == nil)
        #expect(dishes.pausedUntil == nil)
        #expect(dishes.deferralCount == 0)
        #expect(dishes.claimedByMemberID == nil)
        #expect(dishes.claimedExpiresAt == nil)
        #expect(dishes.freshnessAnchorDate == nil)

        try phone.takeBack("Dishes", at: noon.addingTimeInterval(.minutes(5)))
        #expect(dishes.deferredUntilDate == tomorrow)
        #expect(dishes.pausedUntil == tomorrow)
        #expect(dishes.deferralCount == 4)
        #expect(dishes.claimedByMemberID == sam)
        #expect(dishes.claimedExpiresAt == noon.addingTimeInterval(.days(3)))
        #expect(dishes.freshnessAnchorDate == noon.addingTimeInterval(-.days(2)))
        #expect(dishes.lastCompletedAt == nil)
        #expect(dishes.totalCompletionsCount == 0)
        #expect(try phone.completions.isEmpty)
    }

    // MARK: Twice

    @Test("An impatient second tap isn't doing it twice")
    func doubleTap() throws {
        let first = try phone.finish("Dishes", by: alex)
        let second = try phone.finish("Dishes", by: alex, at: noon.addingTimeInterval(2))
        #expect(second?.id == first?.id)
        #expect(try phone.completions.count == 1)
        #expect(dishes.totalCompletionsCount == 1)
        #expect(dishes.lastCompletedAt == noon)
    }

    @Test("Doing it again later counts, and so does someone else doing it")
    func reallyTwice() throws {
        try phone.finish("Dishes", by: alex)
        try phone.finish("Dishes", by: sam, at: noon.addingTimeInterval(20))
        try phone.finish("Dishes", by: alex, at: noon.addingTimeInterval(.minutes(5)))
        #expect(try phone.completions.map(\.completedByMemberID) == [alex, sam, alex])
        #expect(dishes.totalCompletionsCount == 3)
    }

    // MARK: Widgets

    @Test("A widget offers to undo for a few seconds")
    func widgetUndo() throws {
        let completion = try finishFromWidget(at: noon)
        #expect(dishes.pendingUndoCompletionID == completion?.id)
        #expect(dishes.hasActiveUndoGraceWindow(at: noon.addingTimeInterval(4)))
        #expect(!dishes.hasActiveUndoGraceWindow(at: noon.addingTimeInterval(10)))

        try phone.takeBack("Dishes", at: noon.addingTimeInterval(4))
        #expect(!dishes.hasActiveUndoGraceWindow(at: noon.addingTimeInterval(4)))
        #expect(dishes.lastCompletedAt == nil)
    }

    @Test("A second tap on the widget keeps the offer to undo")
    func widgetDoubleTap() throws {
        let first = try finishFromWidget(at: noon)
        let second = try finishFromWidget(at: noon.addingTimeInterval(6))
        #expect(second?.id == first?.id)
        #expect(dishes.hasActiveUndoGraceWindow(at: noon.addingTimeInterval(10)))
    }

    @Test("An offer to undo that has run out is cleared, which isn't an edit")
    func expiredOffer() throws {
        try finishFromWidget(at: noon)
        let lastEdit = dishes.updatedAt
        #expect(try phone.clearExpired(at: noon.addingTimeInterval(4)) == 0)
        #expect(try phone.clearExpired(at: noon.addingTimeInterval(10)) == 1)
        #expect(dishes.pendingUndoCompletionID == nil)
        #expect(dishes.pendingUndoExpiresAt == nil)
        #expect(dishes.lastCompletedAt == noon)
        #expect(dishes.updatedAt == lastEdit)
    }

    // MARK: Some of it

    @discardableResult
    private func doSome(at time: Date = TestTime.noon) throws -> CompletionRecord? {
        try phone.act(at: time) { context, now in
            try TaskActionService.completeTaskPartially(
                taskID: dishes.id,
                byMemberID: alex,
                sprintSecondsElapsed: 180,
                in: context,
                now: now,
                calendar: TestTime.london
            )
        }
    }

    @Test("Doing some of a chore brings it back after half its interval")
    func someOfIt() throws {
        let lastWeek = noon.addingTimeInterval(-.days(8))
        try phone.edit("Dishes", at: lastWeek) { $0.lastCompletedAt = lastWeek }

        let completion = try doSome()
        #expect(completion?.isPartial == true)
        #expect(completion?.sprintSecondsElapsed == 180)
        #expect(dishes.totalCompletionsCount == 1)
        #expect(dishes.lastCompletedAt == lastWeek)
        let snapshot = FreshnessCalculator.snapshot(for: dishes, now: noon, calendar: TestTime.london)
        #expect(!snapshot.isActionableToday)
        #expect(abs(snapshot.batteryFill - 0.5) < 0.01)
        #expect(snapshot.dueDate == noon.addingTimeInterval(.days(3.5)))

        try phone.takeBack("Dishes", at: noon.addingTimeInterval(.minutes(1)))
        #expect(dishes.freshnessAnchorDate == nil)
        #expect(FreshnessCalculator.snapshot(for: dishes, now: noon, calendar: TestTime.london).isActionableToday)
    }

    @Test("Doing some of a daily chore, or one without an interval, brings it back tomorrow", arguments: ScheduleMode.allCases)
    func someOfItToday(mode: ScheduleMode) throws {
        try phone.edit("Dishes", at: noon.addingTimeInterval(-.hours(1))) { chore in
            chore.scheduleMode = mode
            chore.intervalCount = 1
            chore.fixedWeekdays = Array(1...7)
        }
        #expect(FreshnessCalculator.snapshot(for: dishes, now: noon, calendar: TestTime.london).stage != .fresh)

        try doSome()
        let snapshot = FreshnessCalculator.snapshot(for: dishes, now: noon, calendar: TestTime.london)
        #expect(!snapshot.isActionableToday)
        #expect(!snapshot.isOpenFlexiblePickup)
        #expect(dishes.deferredUntilDate == TestTime.date("2026-12-25 08:30"))
    }

    // MARK: Timers

    @Test("Finishing ends the chore's timer and keeps the time without pauses")
    func timed() throws {
        let timer = FocusTimerController.shared
        timer.start(dishes, minutes: 10, now: noon)
        timer.togglePause(now: noon.addingTimeInterval(.minutes(4)))
        timer.togglePause(now: noon.addingTimeInterval(.minutes(9)))

        let completion = try phone.finish("Dishes", by: alex, at: noon.addingTimeInterval(.minutes(12)))
        #expect(completion?.sprintSecondsElapsed == 7 * 60)
        #expect(timer.session == nil)
    }

    @Test("Finishing one chore leaves the timer of another alone")
    func otherTimer() throws {
        let timer = FocusTimerController.shared
        defer { timer.cancel() }
        timer.start(ChoreTask(householdID: UUID(), title: "Laundry"), minutes: 10, now: noon)
        let completion = try phone.finish("Dishes", by: alex, at: noon.addingTimeInterval(.minutes(2)))
        #expect(completion?.sprintSecondsElapsed == nil)
        #expect(timer.session?.taskTitle == "Laundry")
    }

    // MARK: Gone

    @Test("A chore that's gone can't be finished, and that's no error")
    func missingChore() throws {
        try phone.act { context, now in
            let completion = try TaskActionService.completeTask(
                taskID: UUID(),
                byMemberID: alex,
                enableWidgetUndoWindow: true,
                in: context,
                now: now
            )
            #expect(completion == nil)
        }
        #expect(try phone.completions.isEmpty)
    }
}
