import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Sync: what to insert, update, push and delete")
struct SyncDecisionTests {
    private static let rules = SyncRules(valuesWhenRemoved: ["isArchived": .number(1)])

    private static func record(_ title: String, at minutes: Double, isArchived: Bool = false) -> SyncRecord {
        SyncRecord(
            values: ["title": .text(title), "isArchived": .number(isArchived ? 1 : 0)],
            editedAt: time(minutes)
        )
    }

    private static func time(_ minutes: Double) -> Date {
        TestTime.noon.addingTimeInterval(minutes * 60)
    }

    private static func decide(
        base: SyncRecord? = nil,
        local: SyncRecord? = nil,
        remote: SyncRecord? = nil,
        removedAt: Date? = nil
    ) -> SyncDecision {
        SyncMerge.decide(base: base, local: local, remote: remote, removedAt: removedAt, rules: rules)
    }

    // MARK: On one side only

    @Test("Something new here goes to iCloud")
    func newHere() {
        let local = Self.record("Dishes", at: 0)
        #expect(Self.decide(local: local) == SyncDecision(push: local))
    }

    @Test("Something new in iCloud comes here")
    func newThere() {
        let remote = Self.record("Dishes", at: 0)
        #expect(Self.decide(remote: remote) == SyncDecision(local: .insert(remote)))
    }

    @Test("Something missing here comes back, because nobody deleted it")
    func missingHere() {
        let record = Self.record("Dishes", at: 0)
        #expect(Self.decide(base: record, remote: record) == SyncDecision(local: .insert(record)))
    }

    @Test("Something missing in iCloud goes there again, because nobody deleted it")
    func missingThere() {
        let record = Self.record("Dishes", at: 0)
        #expect(Self.decide(base: record, local: record) == SyncDecision(push: record))
    }

    // MARK: On both sides

    @Test("Nothing happens when nothing changed")
    func unchanged() {
        let record = Self.record("Dishes", at: 0)
        #expect(Self.decide(base: record, local: record, remote: record) == SyncDecision())
        #expect(Self.decide(local: record, remote: record) == SyncDecision())
    }

    @Test("A change here goes to iCloud and a change there comes here")
    func oneSide() {
        let base = Self.record("Dishes", at: 0)
        let edited = Self.record("Do the dishes", at: 1)
        #expect(Self.decide(base: base, local: edited, remote: base) == SyncDecision(push: edited))
        #expect(Self.decide(base: base, local: base, remote: edited) == SyncDecision(local: .update(edited)))
    }

    @Test("A combined version is newer than both, so version 1 takes it too")
    func combined() {
        let base = Self.record("Dishes", at: 0)
        let decision = Self.decide(
            base: base,
            local: Self.record("Do the dishes", at: 1),
            remote: Self.record("Dishes", at: 5, isArchived: true)
        )
        let expected = SyncRecord(
            values: ["title": .text("Do the dishes"), "isArchived": .number(1)],
            editedAt: Self.time(5).addingTimeInterval(SyncMerge.editStep)
        )
        #expect(decision == SyncDecision(local: .update(expected), push: expected))
    }

    @Test("Housekeeping travels without looking like someone's edit")
    func housekeeping() {
        let base = Self.record("Dishes", at: 0)
        let tidied = Self.record("Dishes, tidied", at: 0)
        #expect(Self.decide(base: base, local: tidied, remote: base) == SyncDecision(push: tidied))
    }

    // MARK: Deleted

    @Test("A deleted record goes here and is hidden for version 1")
    func deleted() {
        let record = Self.record("Dishes", at: 0)
        let hidden = Self.record("Dishes", at: 5, isArchived: true)
        let removedAt = Self.time(5)
        #expect(Self.decide(base: record, local: record, remote: record, removedAt: removedAt)
            == SyncDecision(local: .delete, push: hidden))
        #expect(Self.decide(base: record, remote: record, removedAt: removedAt) == SyncDecision(push: hidden))
        #expect(Self.decide(base: hidden, remote: hidden, removedAt: removedAt) == SyncDecision())
        #expect(Self.decide(local: record, removedAt: removedAt) == SyncDecision(local: .delete))
        #expect(Self.decide(removedAt: removedAt) == SyncDecision())
    }

    @Test("An edit made here after the deletion brings the record back, visible")
    func editedHereAfterwards() {
        let base = Self.record("Dishes", at: 0)
        let edited = Self.record("Do the dishes", at: 10)
        let decision = Self.decide(
            base: base,
            local: edited,
            remote: Self.record("Dishes", at: 5, isArchived: true),
            removedAt: Self.time(5)
        )
        #expect(decision == SyncDecision(push: edited))
    }

    @Test("An edit made there after the deletion brings the record back here")
    func editedThereAfterwards() {
        let edited = Self.record("Do the dishes", at: 10)
        let decision = Self.decide(base: Self.record("Dishes", at: 0), remote: edited, removedAt: Self.time(5))
        #expect(decision == SyncDecision(local: .insert(edited)))
    }

    @Test("Version 1 sending an old copy of a deleted record doesn't bring it back")
    func oldCopyAfterDeletion() {
        let hidden = Self.record("Dishes", at: 5, isArchived: true)
        let oldCopy = Self.record("Dishes", at: 0)
        #expect(Self.decide(base: hidden, remote: oldCopy, removedAt: Self.time(5)) == SyncDecision(push: hidden))
    }
}
