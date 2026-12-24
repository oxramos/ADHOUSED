import Foundation
import SwiftData
import Testing
@testable import ADHOUSEDCore

@Suite("A home as a file")
@MainActor
struct HomeFileTests {
    @Test("A copy brings everything back to an empty iPhone")
    func fullCopy() throws {
        let phone = try TestPhone(ownsHome: true)
        try phone.setUp(chores: ["Dishes", "Laundry"])
        let home = try #require(try phone.home)
        home.awakeStartMinutes = 7 * 60
        let dishes = try #require(try phone.chore("Dishes"))
        dishes.firstStep = "Turn on the tap"
        dishes.microSteps = ["Rinse", "Stack"]
        dishes.remindersEnabled = false
        dishes.fixedWeekdays = [2, 5]
        dishes.pausedUntil = TestTime.noon.addingTimeInterval(.days(2))
        let sam = try #require(try phone.people.last)
        phone.context.insert(DeferralEvent(taskID: dishes.id, householdID: home.id, reasonTag: "Too tired"))
        try phone.finish("Dishes", by: sam.id)
        dishes.isArchived = true
        let holiday = VacationBreakWindow(
            title: "Holiday",
            startDate: .now.addingTimeInterval(.days(3)),
            endDate: .now.addingTimeInterval(.days(9))
        )
        phone.preferences.vacationBreaks = [holiday]
        phone.preferences.addOrUpdateCustomCatalogTemplate(.plants)
        phone.preferences.openChoresDigestConfig = OpenChoresDigestConfig(weekdays: [1], hour: 9)

        let empty = try TestPhone(ownsHome: true)
        try empty.open(try phone.copy())
        #expect(try empty.home?.id == home.id)
        #expect(try empty.home?.name == "Our place")
        #expect(try empty.home?.awakeStartMinutes == 7 * 60)
        #expect(try empty.people.map(\.displayName) == ["Alex", "Sam"])
        #expect(try empty.titles == ["Dishes", "Laundry"])

        let copy = try #require(try empty.chore("Dishes"))
        #expect(copy.id == dishes.id)
        #expect(copy.syncRecord.values == dishes.syncRecord.values)
        #expect(copy.createdAt == dishes.createdAt)
        #expect(try empty.completions.map(\.id) == phone.completions.map(\.id))
        #expect(try empty.completions.first?.completedByMemberID == sam.id)
        let postponements = try empty.context.fetch(FetchDescriptor<DeferralEvent>())
        #expect(postponements.map(\.reasonTag) == ["Too tired"])

        #expect(empty.preferences.vacationBreaks.map(\.id) == [holiday.id])
        #expect(empty.preferences.customCatalogTemplates.map(\.id) == [StarterChoreTemplate.plants.id])
        #expect(empty.preferences.openChoresDigestConfig.weekdays == [1])
        #expect(empty.preferences.hasCompletedOnboarding)
        #expect(empty.preferences.activeMemberID == (try empty.people.first?.id))
    }

    @Test("Version 1 can open copies made by this version")
    func readableForVersionOne() throws {
        let phone = try TestPhone(ownsHome: true)
        try phone.setUp(chores: ["Dishes"])
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let file = try decoder.decode(VersionOneFile.self, from: try phone.copy())
        #expect(file.householdName == "Our place")
        #expect(file.members.count == 2)
        #expect(file.tasks.first?.title == "Dishes")
        #expect(file.tasks.first?.remindersEnabled == true)
        #expect(file.tasks.first?.updatedAt == TestTime.noon.addingTimeInterval(-.days(7)))
    }

    @Test("Files from version 1 still open")
    func versionOneFile() throws {
        let phone = try TestPhone(ownsHome: true)
        try phone.open(Data(versionOneJSON.utf8))
        #expect(try phone.home?.name == "Big Boss's Fortress")
        let chore = try #require(try phone.chore("Scrub sink"))
        #expect(chore.room == .kitchen)
        #expect(chore.lastCompletedAt == TestTime.date("2026-11-03 09:15", in: TestTime.calendar(in: "UTC")))
        #expect(chore.updatedAt == TestTime.date("2026-11-03 09:15", in: TestTime.calendar(in: "UTC")))
        #expect(chore.firstStep.isEmpty)
        #expect(!chore.remindersEnabled)
        #expect(chore.totalCompletionsCount == 7)
        #expect(try phone.people.map(\.displayName) == ["Big Boss"])
        #expect(try phone.completions.isEmpty)
    }

    @Test("A damaged file changes nothing", arguments: [
        #""intervalCount" : "#, #""title" : "#, #""householdName" : "#
    ])
    func damagedFile(name: String) throws {
        let phone = try TestPhone(ownsHome: true)
        try phone.setUp(chores: ["Dishes", "Laundry"])
        let copy = String(decoding: try phone.copy(), as: UTF8.self)
        let empty = try TestPhone(ownsHome: true)

        // The value got lost, but only in the last place where the name appears.
        let place = try #require(copy.range(of: name, options: .backwards))
        let damaged = copy.replacingCharacters(in: place, with: #""\#(UUID())" : "#)
        #expect(throws: (any Error).self) { try empty.open(Data(damaged.utf8)) }
        #expect(throws: (any Error).self) { try empty.open(Data(copy.utf8.dropLast(20))) }
        #expect(throws: (any Error).self) { try empty.open(Data()) }
        #expect(try empty.home == nil)
        #expect(try empty.titles.isEmpty)
        #expect(!empty.preferences.hasCompletedOnboarding)
    }

    @Test("When the file and the iPhone have the same chore, the newer edit wins", arguments: [true, false])
    func newerEditWins(isFileNewer: Bool) throws {
        let phone = try TestPhone(ownsHome: true)
        try phone.setUp(chores: ["Dishes"])
        let chore = try #require(try phone.chore("Dishes"))
        chore.title = "Dishes and pans"
        chore.totalCompletionsCount = 7
        chore.updatedAt = TestTime.noon
        let copy = try phone.copy()

        chore.title = "Just the dishes"
        chore.totalCompletionsCount = 5
        chore.updatedAt = TestTime.noon.addingTimeInterval(isFileNewer ? -.hours(1) : .hours(1))
        let edited = chore.updatedAt
        try phone.open(copy)
        #expect(chore.title == (isFileNewer ? "Dishes and pans" : "Just the dishes"))
        #expect(chore.updatedAt == max(edited, TestTime.noon))
        #expect(chore.totalCompletionsCount == 7)
        #expect(try phone.chores.count == 1)
    }

    @Test("When both are from the same moment, the file wins, because someone just asked for it")
    func sameMoment() throws {
        let phone = try TestPhone(ownsHome: true)
        try phone.setUp(chores: ["Water the plants"])
        let chore = try phone.find("Water the plants")
        chore.intervalUnit = .weeks
        chore.intervalCount = 2
        chore.energyLevel = .steady
        chore.estimatedMinutes = 12
        chore.sprintDurationMinutes = 10
        chore.nagIntervalMinutes = 120
        chore.intensityTier = .cutoffSystemAlarm
        chore.alarmCutoffMinutes = 21 * 60
        chore.deferralCount = 2
        let copy = try phone.copy()
        let filed = chore.syncRecord

        let usual = ChoreTask(id: chore.id, householdID: chore.householdID, title: "Plants", createdAt: chore.createdAt)
        chore.apply(SyncRecord(values: usual.syncRecord.values, editedAt: chore.updatedAt))
        #expect(chore.title == "Plants")
        try phone.open(copy)
        #expect(chore.syncRecord == filed)
    }

    @Test("Opening a copy of the home as it is changes nothing, not even the fraction of a second")
    func sameState() throws {
        let phone = try TestPhone(ownsHome: true)
        try phone.setUp(chores: ["Dishes"])
        let time = TestTime.noon.addingTimeInterval(0.678)
        let chore = try #require(try phone.chore("Dishes"))
        try phone.finish("Dishes", at: time)
        let before = chore.syncRecord
        let copy = try phone.copy()
        try phone.open(copy)
        try phone.open(copy)
        #expect(chore.syncRecord == before)
        #expect(chore.lastCompletedAt == time)
        #expect(try phone.completions.map(\.completedAt) == [time])
    }

    @Test("Someone else's file adds their chores without renaming the home or bringing their break")
    func someoneElsesFile() throws {
        let sams = try TestPhone(ownsHome: true)
        try sams.setUp(chores: ["Water the plants"], people: ["Sam"])
        try sams.home?.name = "Sam's flat"
        sams.preferences.vacationBreaks = [
            VacationBreakWindow(startDate: .now, endDate: .now.addingTimeInterval(.days(5)))
        ]
        sams.preferences.addOrUpdateCustomCatalogTemplate(.plants)

        let phone = try TestPhone(ownsHome: true)
        try phone.setUp(chores: ["Dishes"], people: ["Alex"])
        try phone.open(try sams.copy())
        #expect(try phone.titles == ["Dishes", "Water the plants"])
        #expect(try phone.home?.name == "Our place")
        #expect(try Set(phone.people.map(\.displayName)) == ["Alex", "Sam"])
        #expect(phone.preferences.vacationBreaks.isEmpty)
        #expect(phone.preferences.customCatalogTemplates.count == 1)
        let homeID = try phone.home?.id
        #expect(try phone.chores.allSatisfy { $0.householdID == homeID })
    }

    @Test("Breaks that are over by now aren't added, because chores would make up for them twice")
    func breaksThatAreOver() throws {
        let phone = try TestPhone(ownsHome: true)
        try phone.setUp(chores: ["Dishes"])
        phone.preferences.vacationBreaks = [
            VacationBreakWindow(startDate: .now.addingTimeInterval(-.days(5)), endDate: .now.addingTimeInterval(-.days(1)))
        ]
        let copy = try phone.copy()
        phone.preferences.vacationBreaks = []
        try phone.open(copy)
        #expect(phone.preferences.vacationBreaks.isEmpty)
    }

    @Test("Completions from another copy are added once, and those that were taken back stay away")
    func completions() throws {
        let phone = try TestPhone(ownsHome: true)
        try phone.setUp(chores: ["Dishes"])
        let chore = try #require(try phone.chore("Dishes"))
        for day in [3.0, 2, 1] { try phone.finish("Dishes", at: TestTime.noon.addingTimeInterval(-.days(day))) }
        let copy = try phone.copy()
        try phone.takeBack("Dishes")
        let kept = try phone.completions.map(\.id)
        #expect(kept.count == 2)

        try phone.open(copy)
        try phone.open(copy)
        #expect(try phone.completions.map(\.id) == kept)
        #expect(chore.lastCompletedAt == TestTime.noon.addingTimeInterval(-.days(2)))
    }

    @Test("A completion in the file counts even if the chore was edited here since")
    func completionElsewhere() throws {
        let phone = try TestPhone(ownsHome: true)
        try phone.setUp(chores: ["Dishes"])
        let other = try TestPhone(ownsHome: true)
        try other.open(try phone.copy())
        try other.finish("Dishes")
        let ours = try #require(try phone.chore("Dishes"))
        try phone.edit("Dishes", at: TestTime.noon.addingTimeInterval(.hours(1))) { $0.title = "Dishes and pans" }
        try phone.open(try other.copy())
        #expect(ours.title == "Dishes and pans")
        #expect(ours.lastCompletedAt == TestTime.noon)
        #expect(try phone.completions.count == 1)
    }

    @Test("A deleted chore comes back with its history, and stays in a shared home too")
    func deletedChore() async throws {
        let iCloud = FakeICloud()
        let alex = try SharingPhone("alex", in: iCloud)
        try alex.phone.setUp(chores: ["Dishes", "Laundry"])
        try await alex.invite()
        let sam = try SharingPhone("sam", in: iCloud)
        try await sam.openInvitation(from: alex)
        try alex.phone.finish("Dishes")
        try await alex.sync()
        let copy = try alex.service.exportHouseholdJSON(in: alex.phone.context)

        // Sam's clock is ahead, so for Alex the chore was deleted in the future.
        sam.now = TestTime.noon.addingTimeInterval(.minutes(5))
        try await sam.sync()
        try sam.phone.delete("Dishes", at: sam.now)
        try await sam.sync()
        try await alex.sync()
        #expect(try alex.titles == ["Laundry"])

        try alex.change { context, _ in try alex.service.importHouseholdJSON(copy, in: context) }
        #expect(try alex.titles == ["Dishes", "Laundry"])
        for phone in [alex, sam, alex, sam] { try await phone.sync() }
        #expect(try alex.titles == ["Dishes", "Laundry"])
        #expect(try sam.titles == ["Dishes", "Laundry"])
        #expect(try alex.phone.completions.count == 1)
        #expect(try sam.phone.completions.count == 1)
    }
}

private extension TestPhone {
    /// The service without iCloud, which files don't need.
    private var service: HouseholdCloudSyncService {
        HouseholdCloudSyncService(cloud: nil, preferences: preferences, defaults: defaults, ledgerFile: ledgerFile)
    }

    func copy() throws -> Data {
        try service.exportHouseholdJSON(in: context)
    }

    func open(_ data: Data) throws {
        try act { context, _ in try service.importHouseholdJSON(data, in: context) }
    }
}

private extension StarterChoreTemplate {
    static let plants = StarterChoreTemplate(
        id: "custom-plants",
        title: "Water balcony herbs",
        iconSymbol: "leaf",
        room: .petsAndPlants,
        intervalUnit: .days,
        intervalCount: 3,
        estimatedMinutes: 4,
        isCustom: true
    )
}

/// The part of version 1 that reads files. It insists on everything that isn't optional here.
private struct VersionOneFile: Decodable {
    struct Member: Decodable {
        let id: UUID
        let displayName: String
        let emoji: String
        let accentHex: String
        let sortOrder: Int
    }

    struct Task: Decodable {
        let id: UUID
        let title: String
        let iconSymbol: String
        let roomRaw: String
        let isArchived: Bool
        let scheduleModeRaw: String
        let intervalUnitRaw: String
        let intervalCount: Int
        let fixedRuleKindRaw: String
        let fixedWeekdaysCSV: String
        let fixedDayOfMonth: Int
        let lastCompletedAt: Date?
        let lastCompletedByMemberID: UUID?
        let updatedAt: Date?
        let pausedUntil: Date?
        let deferredUntilDate: Date?
        let energyLevelRaw: String
        let estimatedMinutes: Int
        let sprintDurationMinutes: Int
        let remindersEnabled: Bool
        let nagIntervalMinutes: Int
        let intensityTierRaw: String
        let alarmCutoffMinutes: Int
        let assignmentModeRaw: String
        let assignedMemberIDsCSV: String
        let currentTurnIndex: Int
        let claimedByMemberID: UUID?
        let claimedExpiresAt: Date?
        let totalCompletionsCount: Int
        let deferralCount: Int
        let firstStep: String?
        let microStepsText: String?
        let freshnessAnchorDate: Date?
    }

    let exportedAt: Date
    let householdID: UUID
    let householdName: String
    let awakeStartMinutes: Int
    let awakeEndMinutes: Int
    let members: [Member]
    let tasks: [Task]
    let vacationBreaks: [VacationBreakWindow]?
    let customCatalogTemplates: [StarterChoreTemplate]?
    let openChoresDigestConfig: OpenChoresDigestConfig?
}

/// What an early 1.x version wrote, before chores had a first step.
private let versionOneJSON = """
{
  "awakeEndMinutes" : 1290,
  "awakeStartMinutes" : 510,
  "exportedAt" : "2026-11-04T18:00:00Z",
  "householdID" : "6D7F3C1E-1B7A-4C0C-9A53-6B0F5B0C2F11",
  "householdName" : "Big Boss's Fortress",
  "members" : [
    {
      "accentHex" : "#4E9F6E",
      "displayName" : "Big Boss",
      "emoji" : "🦊",
      "id" : "0E1B9C52-6D0C-4C8E-8B8B-2B7F0E3C4D55",
      "sortOrder" : 0
    }
  ],
  "tasks" : [
    {
      "alarmCutoffMinutes" : 1200,
      "assignedMemberIDsCSV" : "",
      "assignmentModeRaw" : "anyone",
      "currentTurnIndex" : 0,
      "deferralCount" : 0,
      "energyLevelRaw" : "lowSpoons",
      "estimatedMinutes" : 5,
      "fixedDayOfMonth" : 1,
      "fixedRuleKindRaw" : "weeklyDays",
      "fixedWeekdaysCSV" : "3",
      "iconSymbol" : "sparkles",
      "id" : "A3B0C1D2-1111-4222-8333-444455556666",
      "intensityTierRaw" : "gentlePings",
      "intervalCount" : 7,
      "intervalUnitRaw" : "days",
      "isArchived" : false,
      "lastCompletedAt" : "2026-11-03T09:15:00Z",
      "nagIntervalMinutes" : 60,
      "remindersEnabled" : false,
      "roomRaw" : "kitchen",
      "scheduleModeRaw" : "rollingFromLastDone",
      "sprintDurationMinutes" : 5,
      "title" : "Scrub sink",
      "totalCompletionsCount" : 7,
      "updatedAt" : "2026-11-03T09:15:00Z"
    }
  ]
}
"""
