import CloudKit
import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("What can go wrong with iCloud")
struct CloudSyncErrorTests {
    @Test("CloudKit's errors turn into something the sync understands", arguments: [
        (CKError.Code.networkUnavailable, CloudSyncError.offline),
        (.requestRateLimited, .busy(retryAfter: nil)),
        (.serverResponseLost, .busy(retryAfter: nil)),
        (.quotaExceeded, .storageFull),
        (.zoneNotFound, .homeGone),
        (.userDeletedZone, .homeGone),
        (.permissionFailure, .notAllowed),
        (.serverRecordChanged, .recordChanged),
        (.unknownItem, .recordMissing),
        (.changeTokenExpired, .tokenExpired),
        (.limitExceeded, .tooLarge),
        (.notAuthenticated, .unavailable(.signedOut)),
        (.missingEntitlement, .unavailable(.notInThisBuild)),
        (.invalidArguments, .failed(code: 12))
    ])
    func translation(code: CKError.Code, expected: CloudSyncError) {
        #expect(CloudSyncError.translating(CKError(code)) as? CloudSyncError == expected)
    }

    @Test("iCloud's own waiting time is passed on")
    func retryAfter() {
        let error = CKError(.zoneBusy, userInfo: [CKErrorRetryAfterKey: 30.0])
        #expect(CloudSyncError.translating(error) as? CloudSyncError == .busy(retryAfter: 30))
    }

    @Test("When a batch fails, the item that caused it counts")
    func partialFailure() {
        let causes: [String: any Error] = ["first": CKError(.batchRequestFailed), "second": CKError(.quotaExceeded)]
        let error = CKError(.partialFailure, userInfo: [CKPartialErrorsByItemIDKey: causes])
        #expect(CloudSyncError.translating(error) as? CloudSyncError == .storageFull)
    }

    @Test("Cancelling isn't an error to tell anyone about")
    func cancelling() {
        #expect(CloudSyncError.translating(CKError(.operationCancelled)) is CancellationError)
        #expect(CloudSyncError.translating(CancellationError()) is CancellationError)
    }

    @Test("Errors from elsewhere keep their number")
    func unknownErrors() {
        let error = NSError(domain: "Elsewhere", code: 42)
        #expect(CloudSyncError.translating(error) as? CloudSyncError == .failed(code: 42))
    }

    @Test("Only what passes by itself is tried again")
    func temporary() {
        let passing: [CloudSyncError] = [
            .offline, .busy(retryAfter: nil), .tooManyChanges, .unavailable(.temporarilyUnavailable)
        ]
        let lasting: [CloudSyncError] = [
            .storageFull, .homeGone, .notAllowed, .invitationGone, .unavailable(.signedOut), .databaseUnavailable, .notSaved
        ]
        #expect(passing.filter { !$0.isTemporary } == [])
        #expect(lasting.filter { $0.isTemporary } == [])
    }
}
