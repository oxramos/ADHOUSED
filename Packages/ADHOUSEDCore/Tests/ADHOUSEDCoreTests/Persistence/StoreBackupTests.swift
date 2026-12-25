import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Copies of the database")
final class StoreBackupTests {
    private let folder = FileManager.default.temporaryDirectory
        .appendingPathComponent("adhoused.tests.\(UUID().uuidString)", isDirectory: true)
    private let suiteName = "adhoused.tests.\(UUID().uuidString)"
    private let defaults: UserDefaults

    init() throws {
        defaults = try #require(UserDefaults(suiteName: suiteName))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: suiteName)
    }

    private func write(_ text: String, to name: String) throws {
        try Data(text.utf8).write(to: folder.appendingPathComponent(name))
    }

    private func read(_ name: String, in directory: URL) throws -> String {
        String(decoding: try Data(contentsOf: directory.appendingPathComponent(name)), as: UTF8.self)
    }

    private func names(in directory: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []).sorted()
    }

    private func open(with build: String, after days: Double = 0) {
        StoreBackup.backUpBeforeThisBuildOpensStore(
            build: build,
            defaults: defaults,
            directory: folder,
            now: TestTime.noon + .days(days)
        )
    }

    private var copies: URL { StoreBackup.copies(in: folder) }

    // MARK: Before an update

    @Test("An update copies the database and what SQLite keeps next to it")
    func copiesEverything() throws {
        try write("chores", to: "ADHOUSED.store")
        try write("latest changes", to: "ADHOUSED.store-wal")
        open(with: "10")

        let copy = copies.appendingPathComponent("2026-12-24T120000Z before build 10")
        #expect(names(in: copies) == [copy.lastPathComponent])
        #expect(names(in: copy) == ["ADHOUSED.store", "ADHOUSED.store-wal"])
        #expect(try read("ADHOUSED.store", in: copy) == "chores")
        #expect(try read("ADHOUSED.store-wal", in: copy) == "latest changes")
        #expect(try read("ADHOUSED.store", in: folder) == "chores")
    }

    @Test("Opening the same version again makes no other copy")
    func oncePerBuild() throws {
        try write("before", to: "ADHOUSED.store")
        open(with: "10")
        try write("after", to: "ADHOUSED.store")
        open(with: "10", after: 1)

        let copy = try #require(names(in: copies).first)
        #expect(names(in: copies).count == 1)
        #expect(try read("ADHOUSED.store", in: copies.appendingPathComponent(copy)) == "before")
    }

    @Test("Only the two newest copies stay, also after going back to an older version")
    func keepsTheNewest() throws {
        for (day, build) in ["10", "11", "10", "9"].enumerated() {
            try write("day \(day)", to: "ADHOUSED.store")
            open(with: build, after: Double(day))
        }
        #expect(names(in: copies) == ["2026-12-26T120000Z before build 10", "2026-12-27T120000Z before build 9"])
    }

    @Test("A new iPhone has nothing to copy, and the first chores aren't copied either")
    func nothingToCopy() throws {
        open(with: "10")
        try write("first chores", to: "ADHOUSED.store")
        open(with: "10", after: 1)
        #expect(names(in: folder) == ["ADHOUSED.store"])
    }

    @Test("If a copy can't be made, the next launch tries again")
    func triesAgain() throws {
        try write("chores", to: "ADHOUSED.store")
        // Something is in the way of the folder for the copies.
        try write("in the way", to: "Backups")
        open(with: "10")
        #expect(names(in: folder) == ["ADHOUSED.store", "Backups"])

        try FileManager.default.removeItem(at: copies)
        open(with: "10", after: 1)
        #expect(names(in: copies) == ["2026-12-25T120000Z before build 10"])
    }

    // MARK: When it can't be opened

    @Test("A damaged database moves aside together with what the last sync wrote down")
    func movesAside() throws {
        try write("damaged", to: "ADHOUSED.store")
        try write("latest changes", to: "ADHOUSED.store-wal")
        try write("notes", to: SyncLedgerFile.name)
        try write("something else", to: "Other.plist")
        try StoreBackup.moveDamagedStoreAside(in: folder, now: TestTime.noon)

        let aside = folder.appendingPathComponent("2026-12-24T120000Z damaged")
        #expect(names(in: folder) == [aside.lastPathComponent, "Other.plist"])
        #expect(names(in: aside) == ["ADHOUSED.store", "ADHOUSED.store-wal", SyncLedgerFile.name])
        #expect(try read("ADHOUSED.store", in: aside) == "damaged")
    }

    @Test("If one file can't be moved, all of them stay where they were")
    func allOrNothing() throws {
        try write("damaged", to: "ADHOUSED.store")
        try write("latest changes", to: "ADHOUSED.store-wal")
        let aside = folder.appendingPathComponent("2026-12-24T120000Z damaged")
        try FileManager.default.createDirectory(at: aside, withIntermediateDirectories: true)
        try write("in the way", to: "2026-12-24T120000Z damaged/ADHOUSED.store-wal")

        #expect(throws: (any Error).self) {
            try StoreBackup.moveDamagedStoreAside(in: self.folder, now: TestTime.noon)
        }
        #expect(try read("ADHOUSED.store", in: folder) == "damaged")
        #expect(try read("ADHOUSED.store-wal", in: folder) == "latest changes")
    }
}
