import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("What an iPhone remembers between syncs")
final class SyncLedgerTests {
    private let folder = FileManager.default.temporaryDirectory
        .appendingPathComponent("adhoused.tests.\(UUID().uuidString)", isDirectory: true)
    private let file: SyncLedgerFile
    private let homeID = UUID()

    init() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        file = SyncLedgerFile(url: folder.appendingPathComponent(SyncLedgerFile.name))
    }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    /// A ledger with something in every field.
    private func filledLedger() -> SyncLedger {
        var ledger = SyncLedger(zoneID: "home", isJoining: true)
        ledger.homeID = homeID
        ledger.token = Data([1, 2, 3])
        let record = SyncRecord(
            values: [
                "title": .text("Dishes \u{1F9FD}\nand pans"),
                "intervalCount": .number(-7),
                "dueDate": SyncValue(TestTime.noon),
                "templates": .data(Data("[]".utf8))
            ],
            editedAt: TestTime.noon
        )
        let stamp = CloudStamp(original: Data([4, 5]), savedAt: TestTime.noon, createdAt: nil)
        ledger.records["ChoreTask-1"] = SyncLedger.Entry(record: record, stamp: stamp)
        ledger.unconfirmed["ChoreTask-2"] = record
        ledger.completions[UUID()] = TestTime.noon
        ledger.removals["Removal-1"] = RemovalLog.Entry(id: UUID(), subject: .person, date: TestTime.noon)
        ledger.historyPausedUntil = TestTime.noon
        return ledger
    }

    // MARK: The file

    @Test("Everything it knows survives being saved")
    func savesEverything() throws {
        let ledger = filledLedger()
        try file.save(ledger)
        #expect(file.load(zoneID: "home", homeID: homeID) == ledger)
    }

    @Test("It's only good for the home it was made for")
    func otherHome() throws {
        try file.save(filledLedger())
        #expect(file.load(zoneID: "another home", homeID: homeID) == nil)
        #expect(file.load(zoneID: "home", homeID: UUID()) == nil)
        #expect(file.load(zoneID: "home", homeID: nil) == nil)
    }

    @Test("Before the first sync it isn't tied to the home on this iPhone")
    func beforeTheFirstSync() throws {
        let ledger = SyncLedger(zoneID: "home", isJoining: true)
        try file.save(ledger)
        #expect(file.load(zoneID: "home", homeID: homeID) == ledger)
        #expect(file.load(zoneID: "home", homeID: nil) == ledger)
    }

    @Test("A file that's missing, damaged or deleted counts as none")
    func unreadable() throws {
        #expect(file.load(zoneID: "home", homeID: homeID) == nil)
        try file.save(filledLedger())
        file.delete()
        #expect(file.load(zoneID: "home", homeID: homeID) == nil)
        try Data("not a ledger".utf8).write(to: file.url)
        #expect(file.load(zoneID: "home", homeID: homeID) == nil)
        try file.save(filledLedger())
        #expect(file.load(zoneID: "home", homeID: homeID) != nil)
    }

    // MARK: History

    @Test("Completions and deletions in iCloud are remembered by id and name")
    func notesHistory() {
        var ledger = SyncLedger(zoneID: "home")
        let completion = UUID()
        let removal = RemovalLog.Entry(id: UUID(), subject: .completion, date: TestTime.noon)
        ledger.noteHistory(
            name: CloudKind.completion.name(for: completion),
            kind: CloudKind.completion.rawValue,
            values: ["completedAt": SyncValue(TestTime.noon)]
        )
        ledger.noteHistory(name: removal.cloudName, kind: CloudKind.removal.rawValue, values: removal.cloudValues)
        #expect(ledger.completions == [completion: TestTime.noon])
        #expect(ledger.removals == [removal.cloudName: removal])

        ledger.forgetHistory(name: CloudKind.completion.name(for: completion))
        ledger.forgetHistory(name: removal.cloudName)
        #expect(ledger.completions.isEmpty)
        #expect(ledger.removals.isEmpty)
    }

    @Test("Other kinds of records aren't history, whichever version they come from")
    func otherKinds() {
        var ledger = SyncLedger(zoneID: "home")
        let values = ["completedAt": SyncValue(TestTime.noon)]
        for kind in [CloudKind.home, .person, .chore] {
            ledger.noteHistory(name: kind.name(for: UUID()), kind: kind.rawValue, values: values)
        }
        ledger.noteHistory(name: "Photo-1", kind: "Photo", values: values)
        #expect(ledger == SyncLedger(zoneID: "home"))
    }

    @Test("A deletion only matters to the others if iCloud had the thing")
    func knownRemovals() {
        var ledger = SyncLedger(zoneID: "home")
        let ids = [RemovalLog.Subject.chore, .person, .completion].map { ($0, UUID()) }
        for (subject, id) in ids {
            let removal = RemovalLog.Entry(id: id, subject: subject, date: TestTime.noon)
            #expect(!ledger.knows(removal))
        }
        let entry = SyncLedger.Entry(
            record: SyncRecord(values: [:], editedAt: TestTime.noon),
            stamp: CloudStamp(original: Data(), savedAt: nil, createdAt: nil)
        )
        ledger.records[CloudKind.chore.name(for: ids[0].1)] = entry
        ledger.records[CloudKind.person.name(for: ids[1].1)] = entry
        ledger.completions[ids[2].1] = TestTime.noon
        for (subject, id) in ids {
            #expect(ledger.knows(RemovalLog.Entry(id: id, subject: subject, date: TestTime.noon)))
        }
    }
}
