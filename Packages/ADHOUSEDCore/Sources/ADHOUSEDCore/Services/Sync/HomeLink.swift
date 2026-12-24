import CloudKit
import Foundation

/// Where the shared home lives in iCloud.
struct HomeLink: Codable, Hashable, Sendable {
    /// The account that shared the home, or `nil` when it's this person's own.
    var ownerName: String?
    /// The invitation, so it can be sent to more people.
    var url: URL?

    static let own = HomeLink()

    var isOwn: Bool { ownerName == nil }

    /// Tells the notes about one home apart from those about another.
    var zoneID: String { ownerName ?? "own" }
}

extension ADHOUSEDPreferences {
    /// The home this iPhone shares, or `nil` when it keeps one for itself.
    var homeLink: HomeLink? {
        get {
            let url = cloudShareURLString.flatMap(URL.init(string:))
            guard isAcceptedCloudShareParticipant else { return url.map { HomeLink(url: $0) } }
            // Version 1 let people join their own home.
            let owner = cloudShareZoneOwnerName.flatMap { ["", CKCurrentUserDefaultName].contains($0) ? nil : $0 }
            return HomeLink(ownerName: owner, url: url)
        }
        set {
            isAcceptedCloudShareParticipant = newValue?.isOwn == false
            cloudShareZoneOwnerName = newValue?.ownerName
            cloudShareURLString = newValue?.url?.absoluteString
        }
    }
}
