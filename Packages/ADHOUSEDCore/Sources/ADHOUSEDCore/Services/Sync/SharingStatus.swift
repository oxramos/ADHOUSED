import Foundation

/// Where sharing this home stands, for the sharing screen.
public enum SharingStatus: Equatable, Sendable {
    case unavailable(SharingObstacle)
    case notShared
    /// The home lives in this person's iCloud, and others can join it.
    case sharing
    /// The home lives in someone else's iCloud, and this iPhone joined it.
    case joined
}

/// What keeps this iPhone from sharing a home, with what to do about it.
public enum SharingObstacle: Equatable, Sendable {
    /// The simulator and builds signed without iCloud.
    case notInThisBuild
    case signedOut
    /// Screen Time or a work profile turns iCloud off.
    case restricted
    /// iCloud is set up but not answering.
    case temporarilyUnavailable

    public var message: String {
        switch self {
        case .notInThisBuild:
            "This version of the app can't use iCloud. You can still send a copy of your home as a file."
        case .signedOut:
            "This iPhone isn't signed in to iCloud. Open Settings, tap your name at the top and sign in, then come back."
        case .restricted:
            "iCloud is turned off by Screen Time or a work profile on this iPhone. You can still send a copy of your home as a file."
        case .temporarilyUnavailable:
            "iCloud isn't answering right now. Your chores are safe on this iPhone. Try again in a few minutes."
        }
    }
}

/// Someone who was invited to the home through iCloud.
public struct SharedHomePerson: Identifiable, Equatable, Sendable {
    public let id: String
    /// Their name in iCloud, or `nil` when iCloud doesn't tell.
    public let name: String?
    public let isYou: Bool
    /// The home lives in this person's iCloud.
    public let isOwner: Bool
    /// False while the invitation hasn't been opened yet.
    public let hasJoined: Bool

    public init(id: String, name: String?, isYou: Bool, isOwner: Bool, hasJoined: Bool) {
        self.id = id
        self.name = name
        self.isYou = isYou
        self.isOwner = isOwner
        self.hasJoined = hasJoined
    }
}
