import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Which chore is most pressing")
@MainActor
struct UrgencyTests {
    private let now = TestTime.noon

    /// A weekly chore that has been waiting for this many days. Below zero, there's time left.
    private func chore(_ title: String, waiting days: Double, room: RoomCategory = .kitchen) -> ChoreTask {
        ChoreTask(
            householdID: UUID(),
            title: title,
            room: room,
            intervalCount: 7,
            lastCompletedAt: now.addingTimeInterval(-.days(7 + days))
        )
    }

    private func sorted(_ chores: [ChoreTask], for person: UUID? = nil) -> [String] {
        FreshnessCalculator
            .sortedByUrgency(tasks: chores, forMemberID: person, now: now, calendar: TestTime.london)
            .map(\.task.title)
    }

    @Test("What has waited longest comes first, then today's chores, then the rest")
    func byFreshness() {
        let chores = [
            chore("Fresh", waiting: -6),
            chore("Due today", waiting: 0),
            chore("Due soon", waiting: -1.5),
            chore("Waiting for a week", waiting: 7),
            chore("Waiting for a day", waiting: 1)
        ]
        #expect(sorted(chores) == ["Waiting for a week", "Waiting for a day", "Due today", "Due soon", "Fresh"])
    }

    @Test("Chores that are someone else's turn come after your own, but before those that aren't due")
    func othersComeLater() {
        let me = UUID()
        let theirs = chore("Theirs", waiting: 9)
        theirs.assignmentMode = .assigned
        theirs.assignedMemberIDs = [UUID()]
        let chores = [chore("Not due", waiting: -2), theirs, chore("Anyone's", waiting: 1)]
        #expect(sorted(chores, for: me) == ["Anyone's", "Theirs", "Not due"])
        #expect(sorted(chores) == ["Theirs", "Anyone's", "Not due"])
    }

    @Test("A chore finished from a widget stays on top while it can be undone")
    func justFinished() {
        let done = chore("Just finished", waiting: -7)
        done.pendingUndoCompletionID = UUID()
        done.pendingUndoExpiresAt = now.addingTimeInterval(20)
        let chores = [chore("Waiting", waiting: 7), done]
        #expect(sorted(chores) == ["Just finished", "Waiting"])

        done.pendingUndoExpiresAt = now
        #expect(sorted(chores) == ["Waiting", "Just finished"])
    }

    @Test("Archived chores are left out, and equal ones never swap places")
    func sameEveryTime() {
        let archived = chore("Archived", waiting: 9)
        archived.isArchived = true
        let chores = (1...5).map { _ in chore("Dust", waiting: 1) } + [archived]
        func order(_ chores: [ChoreTask]) -> [UUID] {
            FreshnessCalculator
                .sortedByUrgency(tasks: chores, forMemberID: nil, now: now, calendar: TestTime.london)
                .map(\.task.id)
        }
        #expect(order(chores).count == 5)
        #expect(order(chores.reversed()) == order(chores))
        #expect(order(Array(chores[3...] + chores[..<3])) == order(chores))
    }

    @Test("A room is as fresh as its chores are on average")
    func rooms() {
        let archived = chore("Archived", waiting: 9)
        archived.isArchived = true
        let chores = [
            chore("Just done", waiting: -7),
            chore("Waiting", waiting: 7),
            chore("Elsewhere", waiting: 7, room: .bathroom),
            archived
        ]
        func health(_ room: RoomCategory) -> (averageFill: Double, dueCount: Int, totalCount: Int) {
            FreshnessCalculator.roomHealth(room: room, tasks: chores, now: now, calendar: TestTime.london)
        }
        #expect(health(.kitchen) == (0.5, 1, 2))
        #expect(health(.bathroom) == (0, 1, 1))
        #expect(health(.bedroom) == (1, 0, 0))
    }
}
