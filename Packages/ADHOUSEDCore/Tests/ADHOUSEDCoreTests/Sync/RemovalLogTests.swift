import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Notes about deleted things")
final class RemovalLogTests {
    private let suiteName = "adhoused.tests.\(UUID().uuidString)"
    private let log: RemovalLog
    private let noon = TestTime.noon

    init() throws {
        log = RemovalLog(defaults: try #require(UserDefaults(suiteName: suiteName)))
    }

    deinit {
        UserDefaults.standard.removePersistentDomain(forName: suiteName)
    }

    private func removal(
        _ subject: RemovalLog.Subject,
        id: UUID = UUID(),
        daysAgo: Double = 0
    ) -> RemovalLog.Entry {
        RemovalLog.Entry(id: id, subject: subject, date: noon.addingTimeInterval(-.days(daysAgo)))
    }

    @Test("They're kept in order")
    func order() {
        let entries = [removal(.chore, daysAgo: 1), removal(.person, daysAgo: 3), removal(.completion, daysAgo: 2)]
        entries.forEach { log.add([$0], now: noon) }
        #expect(log.entries == [entries[1], entries[2], entries[0]])
    }

    @Test("Each thing is there once, with the last time it was deleted")
    func latestDate() {
        let dishes = UUID()
        let (first, second) = (removal(.chore, id: dishes, daysAgo: 5), removal(.chore, id: dishes, daysAgo: 1))
        log.add([first], now: noon)
        log.add([second], now: noon)
        #expect(log.entries == [second])
        log.add([first], now: noon)
        #expect(log.entries == [second])
    }

    @Test("Notes about completions go once completions of that time aren't shared anymore, others stay for good")
    func oldNotes() {
        let chore = removal(.chore, daysAgo: 900)
        let person = removal(.person, daysAgo: 800)
        let recent = removal(.completion, daysAgo: 100)
        log.add([chore, person, removal(.completion, daysAgo: 130), recent], now: noon)
        #expect(log.entries == [chore, person, recent])
        log.add([removal(.completion, daysAgo: 2)], now: noon.addingTimeInterval(.days(30)))
        #expect(!log.entries.contains(recent))
    }

    @Test("A note goes when the thing is back")
    func forgetting() {
        let (dishes, laundry) = (removal(.chore), removal(.chore, daysAgo: 1))
        log.add([dishes, laundry], now: noon)
        log.forget([dishes.id, UUID()])
        #expect(log.entries == [laundry])
        log.clear()
        #expect(log.entries.isEmpty)
    }

    @Test("Every deletion has a name of its own in iCloud and reads back the same")
    func cloudNames() throws {
        let dishes = UUID()
        let (first, second) = (removal(.chore, id: dishes, daysAgo: 1), removal(.chore, id: dishes))
        #expect(first.cloudName != second.cloudName)
        #expect(first.cloudName.hasPrefix("Removal-\(dishes.uuidString)-"))
        for subject in [RemovalLog.Subject.chore, .person, .completion] {
            let entry = removal(subject)
            #expect(RemovalLog.Entry(cloudValues: entry.cloudValues) == entry)
        }
    }

    @Test("A kind of deletion that only a later version knows is left alone")
    func unknownKind() {
        var values = removal(.chore).cloudValues
        values["subjectKind"] = .text("photo")
        #expect(RemovalLog.Entry(cloudValues: values) == nil)
        #expect(RemovalLog.Entry(cloudValues: [:]) == nil)
    }
}
