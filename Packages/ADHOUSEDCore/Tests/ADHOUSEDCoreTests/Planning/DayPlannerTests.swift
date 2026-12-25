import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("What fits into a day")
@MainActor
struct DayPlannerTests {
    private let now = TestTime.noon
    private let checkIn = TestTime.date("2026-12-24 09:00")

    /// A weekly chore that has been waiting for this many days.
    private func chore(
        _ title: String,
        _ energy: EnergyLevel = .lowSpoons,
        minutes: Int,
        waiting days: Double = 1
    ) -> ChoreTask {
        ChoreTask(
            householdID: UUID(),
            title: title,
            intervalCount: 7,
            lastCompletedAt: now.addingTimeInterval(-.days(7 + days)),
            energyLevel: energy,
            estimatedMinutes: minutes
        )
    }

    private func pairs(_ chores: [ChoreTask]) -> [(task: ChoreTask, snapshot: TaskFreshnessSnapshot)] {
        chores.map { ($0, FreshnessCalculator.snapshot(for: $0, now: now, calendar: TestTime.london)) }
    }

    /// The titles of the chores that fit, and of those set aside.
    private func plan(
        _ chores: [ChoreTask],
        energy: DailyCapacity.Energy,
        minutes: Int?,
        done: [CompletionRecord] = [],
        for person: UUID? = nil
    ) -> (today: [String], setAside: [String]) {
        let capacity = DailyCapacity(energy: energy, minutesAvailable: minutes, checkedInAt: checkIn)
            .counting(done, by: person, of: chores)
        let result = DayPlanner.buildTodayPlan(from: pairs(chores), capacity: capacity, memberID: person, now: now)
        func titles(_ ids: [UUID]) -> [String] {
            ids.compactMap { id in chores.first { $0.id == id }?.title }
        }
        return (titles(result.planTaskIDs), titles(result.quietDeferredTaskIDs))
    }

    private func pick(_ chores: [ChoreTask], excluding excluded: [ChoreTask] = [], for person: UUID? = nil) -> String? {
        DayPlanner.pickOne(
            from: pairs(chores),
            excluding: Set(excluded.map(\.id)),
            capacity: nil,
            memberID: person,
            now: now
        )?.title
    }

    // MARK: A plan

    @Test("On a day with little energy, easy chores that fit the time stay and big ones wait")
    func littleEnergy() {
        let chores = [
            chore("Scrub the shower", .deepClean, minutes: 25, waiting: 9),
            chore("Wash the dishes", minutes: 4),
            chore("Take out the trash", minutes: 3)
        ]
        let plan = plan(chores, energy: .low, minutes: 10)
        #expect(plan.today == ["Take out the trash", "Wash the dishes"])
        #expect(plan.setAside == ["Scrub the shower"])
    }

    @Test("The day is filled only as far as the time goes")
    func fillsTheTime() {
        let chores = [
            chore("Vacuum", .steady, minutes: 15),
            chore("Mop", .steady, minutes: 10),
            chore("Dust", .steady, minutes: 5)
        ]
        let short = plan(chores, energy: .medium, minutes: 20)
        #expect(short.today == ["Dust", "Mop"])
        #expect(short.setAside == ["Vacuum"])
        #expect(plan(chores, energy: .medium, minutes: nil).setAside.isEmpty)
    }

    @Test("There's always one chore to start with, and it's the shortest that suits the day")
    func neverEmpty() {
        let onlyBigOnes = [chore("Clean the oven", .steady, minutes: 40), chore("Scrub the shower", .deepClean, minutes: 25)]
        #expect(plan(onlyBigOnes, energy: .low, minutes: 5).today == ["Scrub the shower"])

        let tooLong = [chore("Fold laundry", minutes: 15), chore("Unclog the drain", .deepClean, minutes: 8)]
        #expect(plan(tooLong, energy: .low, minutes: 5).today == ["Fold laundry"])
        #expect(plan([], energy: .low, minutes: 5).today.isEmpty)
    }

    // MARK: What's done already

    private func done(minutes: Int, at time: String = "10:00", by person: UUID? = nil) -> CompletionRecord {
        CompletionRecord(
            taskID: UUID(),
            householdID: UUID(),
            completedAt: TestTime.date("2026-12-24 \(time)"),
            completedByMemberID: person,
            sprintSecondsElapsed: minutes * 60
        )
    }

    @Test("What's done since the check-in is taken off the time, so the list gets shorter")
    func timeRunsOut() {
        let chores = [chore("Dust", minutes: 5), chore("Mop", minutes: 10), chore("Vacuum", minutes: 15)]
        #expect(plan(chores, energy: .high, minutes: 30).today == ["Dust", "Mop", "Vacuum"])
        #expect(plan(chores, energy: .high, minutes: 30, done: [done(minutes: 12)]).today == ["Dust", "Mop"])
        #expect(plan(chores, energy: .high, minutes: 30, done: [done(minutes: 27)]).today.isEmpty)
        #expect(plan(chores, energy: .high, minutes: 30, done: [done(minutes: 45)]).setAside == ["Dust", "Mop", "Vacuum"])
    }

    @Test("What was done before the check-in, or by someone else, doesn't count")
    func otherTime() {
        let (me, sam) = (UUID(), UUID())
        let chores = [chore("Mop", minutes: 10)]
        let others = [done(minutes: 60, at: "08:30", by: me), done(minutes: 60, by: sam)]
        #expect(plan(chores, energy: .high, minutes: 15, done: others, for: me).today == ["Mop"])
        #expect(plan(chores, energy: .high, minutes: 15, done: others + [done(minutes: 60, by: me)], for: me).today.isEmpty)
    }

    @Test("With little energy, nothing heavier comes up once the easy ones are done")
    func onlyEasyOnes() {
        let big = [chore("Scrub the shower", .deepClean, minutes: 25)]
        #expect(plan(big, energy: .low, minutes: nil).today == ["Scrub the shower"])
        #expect(plan(big, energy: .low, minutes: nil, done: [done(minutes: 3)]).today.isEmpty)
    }

    @Test("A win without a timer counts with what the chore usually takes")
    func withoutTimer() {
        let mop = chore("Mop", minutes: 20)
        let win = CompletionRecord(taskID: mop.id, householdID: UUID(), completedAt: now)
        let gone = CompletionRecord(taskID: UUID(), householdID: UUID(), completedAt: now)
        let capacity = DailyCapacity(energy: .high, minutesAvailable: 30, checkedInAt: checkIn)
        #expect(capacity.minutesLeft == 30)
        #expect(capacity.counting([win], by: nil, of: [mop]).minutesLeft == 10)
        #expect(capacity.counting([win, gone], by: nil, of: [mop]).minutesLeft == 5)
        #expect(capacity.counting([win, win], by: nil, of: [mop]).minutesLeft == 0)
        #expect(DailyCapacity(energy: .low, minutesAvailable: nil).counting([win], by: nil, of: [mop]).minutesLeft == nil)
    }

    @Test("Chores that aren't due, are archived or were just finished stay out")
    func onlyWhatWaits() {
        let fresh = chore("Water the plants", minutes: 3, waiting: -5)
        let archived = chore("Feed the fish", minutes: 3)
        archived.isArchived = true
        let justDone = chore("Wash the dishes", minutes: 3)
        justDone.pendingUndoCompletionID = UUID()
        justDone.pendingUndoExpiresAt = now.addingTimeInterval(60)

        let plan = plan([fresh, archived, justDone, chore("Dust", minutes: 5)], energy: .high, minutes: nil)
        #expect(plan.today == ["Dust"])
        #expect(plan.setAside.isEmpty)
        #expect(pick([fresh, archived, justDone]) == nil)
    }

    @Test("What has waited longest and what's yours comes first")
    func order() {
        let me = UUID()
        let theirs = chore("Wash the car", minutes: 10, waiting: 3)
        theirs.assignmentMode = .assigned
        theirs.assignedMemberIDs = [UUID()]
        let chores = [chore("Dust", minutes: 10), theirs, chore("Vacuum", minutes: 10, waiting: 5)]
        #expect(plan(chores, energy: .high, minutes: nil, for: me).today == ["Vacuum", "Dust", "Wash the car"])
    }

    @Test("The same chores give the same plan, whatever order they come in")
    func sameEveryTime() {
        let chores = ["Dust", "Mop", "Sweep", "Vacuum", "Dust"].map { chore($0, minutes: 10) }
        let capacity = DailyCapacity(energy: .medium, minutesAvailable: 30, checkedInAt: now)
        let plan = DayPlanner.buildTodayPlan(from: pairs(chores), capacity: capacity, memberID: nil, now: now)
        for shift in chores.indices {
            let turned = Array(chores[shift...] + chores[..<shift])
            #expect(DayPlanner.buildTodayPlan(from: pairs(turned), capacity: capacity, memberID: nil, now: now) == plan)
        }
    }

    // MARK: One chore

    @Test("Asking for another chore gives another one, until there are no others")
    func pickAnother() {
        let first = chore("Vacuum", minutes: 10, waiting: 5)
        let second = chore("Dust", minutes: 10)
        #expect(pick([second, first]) == "Vacuum")
        #expect(pick([second, first], excluding: [first]) == "Dust")
        #expect(pick([second, first], excluding: [first, second]) == "Vacuum")
        #expect(pick([]) == nil)
    }

    @Test("A chore for whenever someone can may be picked, but doesn't fill up the day")
    func whenever() {
        let baseboards = ChoreTask(householdID: UUID(), title: "Wipe baseboards", scheduleMode: .flexibleWhenAble)
        #expect(pick([baseboards]) == "Wipe baseboards")
        let plan = plan([baseboards], energy: .high, minutes: nil)
        #expect(plan.today.isEmpty)
        #expect(plan.setAside.isEmpty)
    }
}
