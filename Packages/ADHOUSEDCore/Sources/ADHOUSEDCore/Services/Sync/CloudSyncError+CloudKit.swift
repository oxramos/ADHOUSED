import CloudKit
import Foundation

extension CloudSyncError {
    /// Turns whatever CloudKit throws into something the sync can act on and people can read.
    static func translating(_ error: any Error) -> any Error {
        if error is CloudSyncError || error is CancellationError { return error }
        guard let error = error as? CKError else { return CloudSyncError.failed(code: (error as NSError).code) }
        if error.code == .operationCancelled { return CancellationError() }
        if error.code == .partialFailure, let cause = error.cause { return CloudSyncError(cause) }
        return CloudSyncError(error)
    }

    private init(_ error: CKError) {
        self = switch error.code {
        case .networkUnavailable: .offline
        case .networkFailure, .serviceUnavailable, .requestRateLimited, .zoneBusy, .serverResponseLost, .batchRequestFailed:
            .busy(retryAfter: error.retryAfterSeconds)
        case .quotaExceeded: .storageFull
        case .zoneNotFound, .userDeletedZone: .homeGone
        case .permissionFailure: .notAllowed
        case .serverRecordChanged: .recordChanged
        case .unknownItem: .recordMissing
        case .changeTokenExpired: .tokenExpired
        case .limitExceeded: .tooLarge
        case .notAuthenticated: .unavailable(.signedOut)
        case .managedAccountRestricted: .unavailable(.restricted)
        case .accountTemporarilyUnavailable: .unavailable(.temporarilyUnavailable)
        case .badContainer, .missingEntitlement: .unavailable(.notInThisBuild)
        default: .failed(code: error.code.rawValue)
        }
    }
}

private extension CKError {
    /// The error behind a partial failure. The rest of a batch fails along with the item that caused it.
    var cause: CKError? {
        let errors = (partialErrorsByItemID ?? [:]).values.compactMap { $0 as? CKError }
        return errors.first { $0.code != .batchRequestFailed } ?? errors.first
    }
}
