import CloudKit
import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Which home this iPhone shares")
struct HomeLinkTests {
    private let preferences = ADHOUSEDPreferences(defaults: UserDefaults(suiteName: "adhoused.tests.\(UUID())") ?? .standard)
    private let url = URL(string: "https://www.icloud.com/share/abc")

    @Test("A home that was never shared has no link")
    func notShared() {
        #expect(preferences.homeLink == nil)
    }

    @Test("What version 1 stored is understood")
    func versionOne() {
        preferences.cloudShareURLString = url?.absoluteString
        #expect(preferences.homeLink == HomeLink(url: url))
        #expect(preferences.homeLink?.isOwn == true)

        preferences.isAcceptedCloudShareParticipant = true
        preferences.cloudShareZoneOwnerName = "_sam"
        #expect(preferences.homeLink == HomeLink(ownerName: "_sam", url: url))
        #expect(preferences.homeLink?.isOwn == false)
    }

    @Test("Someone who joined their own home in version 1 owns it", arguments: ["", CKCurrentUserDefaultName])
    func joinedOwnHome(ownerName: String) {
        preferences.isAcceptedCloudShareParticipant = true
        preferences.cloudShareZoneOwnerName = ownerName
        #expect(preferences.homeLink?.isOwn == true)
    }

    @Test("A link is stored and removed completely")
    func roundTrip() {
        let link = HomeLink(ownerName: "_sam", url: url)
        preferences.homeLink = link
        #expect(preferences.homeLink == link)
        #expect(preferences.isAcceptedCloudShareParticipant)

        preferences.homeLink = nil
        #expect(preferences.homeLink == nil)
        #expect(!preferences.isAcceptedCloudShareParticipant)
        #expect(preferences.cloudShareZoneOwnerName == nil)
        #expect(preferences.cloudShareURLString == nil)
    }
}
