import Foundation
import Testing
@testable import ADHOUSEDCore

/// Two iPhones changed the same record. Every test compares three versions: `base`, which both had, `local` and `remote`.
@Suite("Sync: merging two versions")
struct SyncMergeTests {
    private static let rules = SyncRules(
        groups: [["unit", "count"], ["doneAt", "doneBy"]],
        optional: ["doneAt", "doneBy", "pausedUntil"],
        counters: ["total"],
        laterDateWins: ["doneAt"],
        listPrefixes: ["break:"]
    )

    private static let base = record(
        ["title": .text("Dishes"), "room": .text("kitchen"), "unit": .text("days"), "count": .number(1), "total": .number(4)],
        editedAt: 0
    )

    private static func record(_ values: [String: SyncValue], editedAt minutes: Double) -> SyncRecord {
        SyncRecord(values: values, editedAt: TestTime.noon.addingTimeInterval(minutes * 60))
    }

    private static func edit(_ changes: [String: SyncValue?], at minutes: Double) -> SyncRecord {
        var record = base
        for (name, value) in changes { record.values[name] = value }
        record.editedAt = TestTime.noon.addingTimeInterval(minutes * 60)
        return record
    }

    private static func merge(_ local: SyncRecord, _ remote: SyncRecord, base: SyncRecord? = Self.base) -> SyncRecord {
        SyncMerge.merge(base: base, local: local, remote: remote, rules: rules)
    }

    @Test("Edits to different things both survive")
    func differentThings() {
        let merged = Self.merge(
            Self.edit(["title": .text("Do the dishes")], at: 1),
            Self.edit(["room": .text("living")], at: 2)
        )
        #expect(merged["title"] == .text("Do the dishes"))
        #expect(merged["room"] == .text("living"))
        #expect(merged.editedAt == TestTime.noon.addingTimeInterval(120))
    }

    @Test("When both changed the same thing, the newer edit wins", arguments: [(1.0, 2.0, "there"), (2.0, 1.0, "here")])
    func sameThing(localTime: Double, remoteTime: Double, winner: String) {
        let merged = Self.merge(
            Self.edit(["title": .text("here")], at: localTime),
            Self.edit(["title": .text("there")], at: remoteTime)
        )
        #expect(merged["title"] == .text(winner))
    }

    @Test("iCloud's version wins a tie")
    func tie() {
        let merged = Self.merge(
            Self.edit(["title": .text("here")], at: 1),
            Self.edit(["title": .text("there")], at: 1)
        )
        #expect(merged["title"] == .text("there"))
    }

    @Test("An edit isn't lost because the other iPhone's clock runs ahead")
    func clockAhead() {
        let merged = Self.merge(
            Self.edit(["title": .text("Do the dishes")], at: 1),
            Self.edit(["room": .text("living")], at: 500)
        )
        #expect(merged["title"] == .text("Do the dishes"))
    }

    @Test("Values that belong together come from one side")
    func groups() {
        let merged = Self.merge(
            Self.edit(["unit": .text("weeks")], at: 1),
            Self.edit(["count": .number(3)], at: 2)
        )
        #expect(merged["unit"] == .text("days"))
        #expect(merged["count"] == .number(3))
    }

    @Test("Completions counted on both sides add up")
    func counters() {
        let merged = Self.merge(
            Self.edit(["total": .number(6)], at: 1),
            Self.edit(["total": .number(5)], at: 2)
        )
        #expect(merged["total"] == .number(7))
    }

    @Test("Something sent before the answer got lost doesn't count twice")
    func ownChangeComesBack() {
        let sent = Self.edit(["total": .number(5)], at: 1)
        #expect(Self.merge(sent, sent)["total"] == .number(5))
    }

    @Test("The later completion wins, even if the other side saved last")
    func laterCompletion() {
        let noon = SyncValue(TestTime.noon)
        let evening = SyncValue(TestTime.noon.addingTimeInterval(.hours(6)))
        let merged = Self.merge(
            Self.edit(["doneAt": evening, "doneBy": .text("Alex")], at: 1),
            Self.edit(["doneAt": noon, "doneBy": .text("Sam")], at: 2)
        )
        #expect(merged["doneAt"] == evening)
        #expect(merged["doneBy"] == .text("Alex"))
    }

    @Test("Taking back a completion isn't undone by the other side's older copy")
    func takenBack() {
        var base = Self.base
        base.values["doneAt"] = SyncValue(TestTime.noon)
        var local = base
        local.values["doneAt"] = nil
        local.editedAt = TestTime.noon.addingTimeInterval(60)
        #expect(Self.merge(local, base, base: base)["doneAt"] == nil)
    }

    @Test("A cleared value stays cleared, a value an older app version doesn't know stays filled")
    func missingValues() {
        var base = Self.base
        base.values["pausedUntil"] = SyncValue(TestTime.noon)
        var remote = base
        remote.values["pausedUntil"] = nil
        remote.values["room"] = nil
        remote.editedAt = TestTime.noon.addingTimeInterval(60)

        let merged = Self.merge(base, remote, base: base)
        #expect(merged["pausedUntil"] == nil)
        #expect(merged["room"] == .text("kitchen"))
    }

    @Test("List entries added on both sides survive, removed ones go")
    func lists() {
        var base = Self.base
        base.values["break:a"] = .text("a")
        base.values["break:b"] = .text("b")
        var local = base
        local.values["break:a"] = nil
        local.values["break:c"] = .text("c")
        var remote = base
        remote.values["break:d"] = .text("d")

        let merged = Self.merge(local, remote, base: base)
        #expect(Set(merged.values.keys.filter { $0.hasPrefix("break:") }) == ["break:b", "break:c", "break:d"])
    }

    @Test("An old copy that version 1 pushed over newer edits doesn't win")
    func staleOverwrite() {
        let agreed = Self.edit(["title": .text("Do the dishes"), "total": .number(9)], at: 10)
        let merged = Self.merge(agreed, Self.base, base: agreed)
        #expect(merged == agreed)
    }

    // MARK: Without a common version

    @Test("Without a common version the newer one wins as a whole", arguments: [(1.0, 2.0, "there"), (2.0, 1.0, "here")])
    func strangers(localTime: Double, remoteTime: Double, winner: String) {
        let merged = Self.merge(
            Self.edit(["title": .text("here"), "total": .number(9)], at: localTime),
            Self.edit(["title": .text("there"), "total": .number(3)], at: remoteTime),
            base: nil
        )
        #expect(merged["title"] == .text(winner))
        #expect(merged["total"] == .number(9))
    }

    @Test("Without a common version, lists are combined")
    func strangersLists() {
        let merged = Self.merge(
            Self.edit(["break:a": .text("a")], at: 1),
            Self.edit(["break:b": .text("b")], at: 2),
            base: nil
        )
        #expect(merged["break:a"] == .text("a"))
        #expect(merged["break:b"] == .text("b"))
    }

    // MARK: After a lost answer

    private static func agreed(base: SyncRecord?, sent: SyncRecord?, remote: SyncRecord?) -> SyncRecord? {
        SyncMerge.agreed(base: base, sent: sent, remote: remote, rules: rules)
    }

    @Test("What was sent counts as agreed once iCloud has it")
    func arrived() {
        let sent = Self.edit(["title": .text("Do the dishes"), "total": .number(5)], at: 1)
        #expect(Self.agreed(base: Self.base, sent: sent, remote: sent) == sent)
        #expect(Self.agreed(base: nil, sent: sent, remote: Self.base) == sent)
    }

    @Test("What was sent doesn't count when it never arrived")
    func neverArrived() {
        let sent = Self.edit(["title": .text("Do the dishes")], at: 1)
        #expect(Self.agreed(base: Self.base, sent: sent, remote: Self.base) == Self.base)
        #expect(Self.agreed(base: Self.base, sent: sent, remote: nil) == Self.base)
        #expect(Self.agreed(base: Self.base, sent: nil, remote: sent) == Self.base)
    }

    @Test("When someone else changed it after it arrived, their part isn't agreed yet")
    func arrivedAndChanged() {
        let sent = Self.edit(["title": .text("Do the dishes"), "total": .number(5)], at: 1)
        let remote = Self.edit(["title": .text("Do the dishes"), "room": .text("living"), "total": .number(6)], at: 2)
        let agreed = Self.agreed(base: Self.base, sent: sent, remote: remote)
        #expect(agreed?["title"] == .text("Do the dishes"))
        #expect(agreed?["room"] == .text("kitchen"))
        #expect(agreed?["total"] == .number(4))
    }
}
