import Foundation

/// Keeps copies of the database files, so a failed migration never costs the person their chore history.
enum StoreBackup {
    private static let lastBuildKey = "adhoused.lastBuildThatOpenedStore"
    private static let copiesKept = 2

    static func copies(in directory: URL) -> URL {
        directory.appendingPathComponent("Backups", isDirectory: true)
    }

    /// Copies the database once for every build that opens it. If that doesn't work, for example because storage is
    /// full, the next launch tries again.
    static func backUpBeforeThisBuildOpensStore(
        build: String? = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String,
        defaults: UserDefaults = SharedAppGroup.sharedUserDefaults,
        directory: URL = SharedAppGroup.storeDirectory,
        now: Date = .now
    ) {
        guard let build, defaults.string(forKey: lastBuildKey) != build else { return }
        let copies = copies(in: directory)
        do {
            try copy(
                databaseFiles(in: directory),
                to: copies.appendingPathComponent("\(stamp(now)) before build \(build)", isDirectory: true)
            )
        } catch {
            return
        }
        defaults.set(build, forKey: lastBuildKey)
        removeOldCopies(in: copies)
    }

    /// Moves a database that can't be opened into a folder of its own, all of it or nothing.
    static func moveDamagedStoreAside(in directory: URL = SharedAppGroup.storeDirectory, now: Date = .now) throws {
        let manager = FileManager.default
        let folder = directory.appendingPathComponent("\(stamp(now)) damaged", isDirectory: true)
        try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        // What the last sync wrote down is about the chores in this database, so it goes along.
        let ledger = directory.appendingPathComponent(SyncLedgerFile.name)
        let files = databaseFiles(in: directory) + [ledger].filter { manager.fileExists(atPath: $0.path) }
        var moved: [URL] = []
        do {
            for file in files {
                try manager.moveItem(at: file, to: folder.appendingPathComponent(file.lastPathComponent))
                moved.append(file)
            }
        } catch {
            for file in moved {
                try? manager.moveItem(at: folder.appendingPathComponent(file.lastPathComponent), to: file)
            }
            throw error
        }
    }

    /// Puts the copy together somewhere else first, so there's never half a copy among the good ones.
    private static func copy(_ files: [URL], to folder: URL) throws {
        guard !files.isEmpty else { return }
        let manager = FileManager.default
        let unfinished = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? manager.removeItem(at: unfinished) }
        try manager.createDirectory(at: unfinished, withIntermediateDirectories: true)
        for file in files {
            try manager.copyItem(at: file, to: unfinished.appendingPathComponent(file.lastPathComponent))
        }
        try manager.createDirectory(at: folder.deletingLastPathComponent(), withIntermediateDirectories: true)
        try manager.moveItem(at: unfinished, to: folder)
    }

    /// The names start with the date, so they sort by age.
    private static func removeOldCopies(in folder: URL) {
        let manager = FileManager.default
        let copies = (try? manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for copy in copies.sorted(by: { $0.lastPathComponent > $1.lastPathComponent }).dropFirst(copiesKept) {
            try? manager.removeItem(at: copy)
        }
    }

    /// The database and the files SQLite keeps next to it.
    private static func databaseFiles(in directory: URL) -> [URL] {
        ["", "-wal", "-shm"]
            .map { directory.appendingPathComponent(SharedAppGroup.databaseName + $0) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    private static func stamp(_ date: Date) -> String {
        date.formatted(.iso8601.timeSeparator(.omitted))
    }
}
