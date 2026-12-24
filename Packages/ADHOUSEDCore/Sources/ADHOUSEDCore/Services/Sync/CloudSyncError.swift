import Foundation

/// What can go wrong between this iPhone and iCloud, in words that say what happened and what to do next.
public enum CloudSyncError: LocalizedError, Equatable, Sendable {
    case unavailable(SharingObstacle)
    case offline
    case storageFull
    /// iCloud asked to wait, or didn't answer in time.
    case busy(retryAfter: TimeInterval?)
    /// The home isn't in iCloud anymore, or this person can't see it anymore.
    case homeGone
    /// The invitation that someone opened leads nowhere anymore.
    case invitationGone
    /// The person who shared the home lets this one look but not change anything.
    case notAllowed
    /// Someone kept changing the same things while they were being saved.
    case tooManyChanges
    /// This iPhone's own data can't be read, so nothing may be compared with it.
    case databaseUnavailable
    /// This iPhone couldn't keep what the others changed.
    case notSaved
    case failed(code: Int)

    // The rest never reaches a person. The sync deals with them itself.

    /// iCloud has a newer version than the one the change was based on.
    case recordChanged
    case recordMissing
    case tokenExpired
    case tooLarge

    /// Whether trying again later can help without anyone doing something about it.
    var isTemporary: Bool {
        switch self {
        case .offline, .busy, .tooManyChanges, .unavailable(.temporarilyUnavailable): true
        default: false
        }
    }

    public var errorDescription: String? {
        switch self {
        case .unavailable(let obstacle):
            obstacle.message
        case .offline:
            "This iPhone is offline. Your changes are saved here and go to the others once you're connected."
        case .storageFull:
            "The iCloud storage that holds this home is full. Free up some space, then sync again."
        case .busy:
            "iCloud is busy right now. Your changes are saved on this iPhone. Try again in a few minutes."
        case .homeGone:
            "This home isn't shared anymore. Everything is still on this iPhone. Send a new invitation to share it again."
        case .invitationGone:
            "This invitation doesn't work anymore. Ask for a new one."
        case .notAllowed:
            "You can look at this home but not change it. Ask the person who shared it to let you make changes."
        case .tooManyChanges:
            "Someone else is changing the same chores right now. Your changes are saved on this iPhone. Try again in a moment."
        case .databaseUnavailable:
            "The app couldn't open your home, so it didn't sync. Restart your iPhone and open the app again."
        case .notSaved:
            "This iPhone couldn't save what the others changed. Make sure it has free storage, then sync again."
        case .failed(let code):
            "iCloud couldn't sync this home (error \(code)). Your changes are saved on this iPhone. Try again later."
        case .recordChanged, .recordMissing, .tokenExpired, .tooLarge:
            "The sync didn't finish. Your changes are saved on this iPhone. Try again in a moment."
        }
    }
}
