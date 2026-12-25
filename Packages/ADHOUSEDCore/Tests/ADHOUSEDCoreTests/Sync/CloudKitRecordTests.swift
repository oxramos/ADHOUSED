import CloudKit
import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Records in CloudKit's own form")
struct CloudKitRecordTests {
    private let zoneID = CKRecordZone.ID(zoneName: HouseholdCloudSyncService.zoneName, ownerName: CKCurrentUserDefaultName)

    @Test("Every kind of value survives the way there and back")
    func values() throws {
        let values: [String: SyncValue] = [
            "title": .text("Water the plants"),
            "intervalCount": .number(3),
            "lastCompletedAt": SyncValue(TestTime.noon),
            "customCatalogJSON": .data(Data("[]".utf8))
        ]
        let save = CloudSave(name: "ChoreTask-1", kind: "ChoreTask", values: values)
        let record = try #require(save.record(in: zoneID))
        let read = try CloudRecord(record)
        #expect(read.name == "ChoreTask-1")
        #expect(read.kind == "ChoreTask")
        #expect(read.values == values)
    }

    @Test("A change is based on the version iCloud sent, so values this app doesn't know stay")
    func changes() throws {
        let known = CKRecord(recordType: "ChoreTask", recordID: CKRecord.ID(recordName: "ChoreTask-1", zoneID: zoneID))
        known["title"] = "Dishes" as CKRecordValue
        known["fromTheFuture"] = 5 as CKRecordValue
        known["pausedUntil"] = TestTime.noon as CKRecordValue

        let save = CloudSave(
            name: "ChoreTask-1",
            kind: "ChoreTask",
            values: ["title": .text("Do the dishes")],
            emptied: ["pausedUntil"],
            original: try CloudStamp(known).original
        )
        let record = try #require(save.record(in: zoneID))
        #expect(record.recordID == known.recordID)
        #expect(record["title"] as? String == "Do the dishes")
        #expect(record["fromTheFuture"] as? Int == 5)
        #expect(record["pausedUntil"] == nil)
        #expect(record.changedKeys().contains("pausedUntil"))
    }

    @Test("Everything belongs to the home, which is what makes it visible to people who join")
    func parents() throws {
        let chore = try #require(CloudSave(name: "ChoreTask-1", kind: "ChoreTask", values: [:]).record(in: zoneID))
        #expect(chore.parent?.recordID.recordName == CloudKind.homeName)
        let home = try #require(CloudSave(name: CloudKind.homeName, kind: "Household", values: [:]).record(in: zoneID))
        #expect(home.parent == nil)
    }

    @Test("A change based on something unreadable isn't sent, because it could overwrite someone's edit")
    func damagedVersion() {
        let save = CloudSave(name: "ChoreTask-1", kind: "ChoreTask", values: [:], original: Data("damaged".utf8))
        #expect(save.record(in: zoneID) == nil)
    }
}
