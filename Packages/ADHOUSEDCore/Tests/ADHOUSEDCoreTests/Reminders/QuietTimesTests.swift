import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("What reminders leave out")
@MainActor
struct QuietTimesTests {
    /// 10 AM on Monday, November 9, 2026.
    private let now = TestTime.date("2026-11-09 10:00")
    private let calendar = TestTime.london
    private let household = Household(name: "Our place", awakeStartMinutes: 8 * 60, awakeEndMinutes: 22 * 60)

    private func chore(_ title: String, _ mode: ScheduleMode = .rollingFromLastDone, reminds: Bool = true) -> ChoreTask {
        ChoreTask(
            householdID: household.id,
            title: title,
            scheduleMode: mode,
            lastCompletedAt: now.addingTimeInterval(-.days(21)),
            remindersEnabled: reminds,
            createdAt: now.addingTimeInterval(-.days(60))
        )
    }

    private func reminders(
        for chores: [ChoreTask],
        summary: OpenChoresDigestConfig = OpenChoresDigestConfig(isEnabled: false),
        setAside: Set<UUID> = []
    ) -> [PlannedNagSlot] {
        var options = ReminderOptions()
        options.weeklySummary = summary
        options.setAsideToday = setAside
        let due = DueCalendar(household: household, breaks: [], memberID: nil, now: now, calendar: calendar)
        return ReminderPlanner(chores: chores, due: due, options: options).slots()
    }

    @Test("While the whole home is paused, nothing goes out")
    func pausedHome() throws {
        let chores = [chore("Wash the dishes")]
        #expect(try #require(reminders(for: chores).first).fireDate < TestTime.date("2026-11-09 13:00"))

        household.awayPauseUntil = TestTime.date("2026-11-09 13:00")
        #expect(try #require(reminders(for: chores).first).fireDate == TestTime.date("2026-11-09 13:00"))
    }

    @Test("Chores that don't fit into today aren't brought up before tomorrow")
    func setAside() {
        let (dishes, shower) = (chore("Wash the dishes"), chore("Scrub the shower"))
        let planned = reminders(for: [dishes, shower], setAside: [shower.id])
        let today = planned.filter { calendar.isDate($0.fireDate, inSameDayAs: now) }
        #expect(!today.isEmpty)
        #expect(today.allSatisfy { $0.taskID == dishes.id })
        #expect(planned.contains { $0.taskID == shower.id })
    }

    @Test("Chores for whenever someone can only come up in the weekly summary, and only if they want reminders")
    func weeklySummary() {
        let chores = [
            chore("Wipe baseboards", .flexibleWhenAble),
            chore("Organize the pantry", .flexibleWhenAble, reminds: false)
        ]
        let mondaysAndThursdays = OpenChoresDigestConfig(isEnabled: true, weekdays: [2, 5], hour: 19, minute: 0)
        let planned = reminders(for: chores, summary: mondaysAndThursdays)
        #expect(planned.map(\.fireDate) == [
            TestTime.date("2026-11-09 19:00"), TestTime.date("2026-11-12 19:00"), TestTime.date("2026-11-16 19:00")
        ])
        for slot in planned {
            #expect(slot.isWeeklyDigestSummary)
            #expect(slot.bundledTaskTitles == ["Wipe baseboards"])
        }
        #expect(reminders(for: chores).isEmpty)
    }

    @Test("Whoever asks for reminders to catch up gets a home that's tidied up, however many ask at once")
    func askingAtOnce() async throws {
        let phone = try TestPhone.alone(with: ["Take out the trash"])
        try phone.act { context, now in
            _ = try TaskActionService.completeTask(
                taskID: phone.find("Take out the trash").id,
                byMemberID: nil,
                enableWidgetUndoWindow: true,
                in: context,
                now: now
            )
        }
        #expect(try phone.find("Take out the trash").pendingUndoCompletionID != nil)

        let later = TestTime.noon.addingTimeInterval(.minutes(1))
        async let first: Void = ReminderCoordinator.shared.reconcileAll(in: phone.context, now: later)
        async let second: Void = ReminderCoordinator.shared.reconcileAll(in: phone.context, now: later)
        async let third: Void = ReminderCoordinator.shared.reconcileAll(in: phone.context, now: later)
        _ = await (first, second, third)
        #expect(try phone.find("Take out the trash").pendingUndoCompletionID == nil)
    }
}
