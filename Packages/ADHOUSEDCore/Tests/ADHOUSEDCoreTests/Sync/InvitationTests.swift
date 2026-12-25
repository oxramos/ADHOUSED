import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Inviting and joining")
@MainActor
struct InvitationTests {
    private let iCloud = FakeICloud()

    @Test("The invitation is ready once the whole home is in iCloud")
    func invite() async throws {
        let alex = try SharingPhone("alex", in: iCloud)
        try alex.phone.setUp(chores: ["Dishes", "Laundry"])
        #expect(alex.service.status == .notShared)

        let url = try await alex.invite()
        let home = try #require(alex.account.home)
        #expect(home.names(of: .chore).count == 2)
        #expect(home.names(of: .person).count == 2)
        #expect(alex.service.status == .sharing)
        #expect(alex.phone.preferences.cloudShareURLString == url.absoluteString)
        #expect(alex.service.lastSyncedAt == TestTime.noon)
    }

    @Test("Whoever joins gets the home and brings their own chores along")
    func join() async throws {
        let (alex, sam) = try await neighbors()
        try sam.phone.setUp(chores: ["Water the plants"], people: ["Sam"])
        let sams = try #require(try sam.phone.people.first)
        sam.phone.preferences.activeMemberID = sams.id

        try await sam.openInvitation(from: alex)
        #expect(sam.service.status == .joined)
        #expect(try sam.titles == ["Dishes", "Laundry", "Water the plants"])
        #expect(try sam.phone.home?.name == "Our place")
        #expect(sam.phone.preferences.activeMemberID == sams.id)

        try await alex.sync()
        #expect(try alex.titles == ["Dishes", "Laundry", "Water the plants"])
        #expect(sam.account.subscriptions == [HomeLink(ownerName: "alex", url: FakeAccount.url(of: "alex"))])
    }

    @Test("A new iPhone that joins starts out as the second person in the home")
    func joinWithNothing() async throws {
        let (alex, sam) = try await neighbors()
        try await sam.openInvitation(from: alex)
        let people = try sam.phone.people
        #expect(people.map(\.displayName) == ["Alex", "Sam"])
        #expect(sam.phone.preferences.activeMemberID == people.last?.id)
        #expect(sam.phone.preferences.hasCompletedOnboarding)
    }

    @Test("Opening the same invitation again changes nothing")
    func joinTwice() async throws {
        let (alex, sam) = try await neighbors()
        try await sam.openInvitation(from: alex)
        let changes = sam.phone.timesToldAboutChanges
        let link = sam.phone.preferences.homeLink
        try await sam.openInvitation(from: alex)
        #expect(sam.phone.preferences.homeLink == link)
        #expect(sam.phone.timesToldAboutChanges == changes)
        #expect(try sam.titles == ["Dishes", "Laundry"])
    }

    @Test("Two people who invite each other end up in the same home")
    func mutualInvitations() async throws {
        let (alex, sam) = try await neighbors()
        try sam.phone.setUp(chores: ["Water the plants"], people: ["Sam"])
        try await sam.invite()

        try await sam.openInvitation(from: alex)
        try await alex.openInvitation(from: sam)
        #expect(sam.service.status == .joined)
        #expect(alex.service.status == .sharing)
        #expect(try alex.titles == ["Dishes", "Laundry", "Water the plants"])
        #expect(try sam.titles == alex.titles)
    }

    @Test("Joining another home clears away an own one that nobody joined")
    func leftoverInvitation() async throws {
        let (alex, sam) = try await neighbors()
        try sam.phone.setUp(chores: ["Water the plants"], people: ["Sam"])
        try await sam.invite()
        try await sam.openInvitation(from: alex)
        #expect(sam.account.home == nil)
        #expect(try sam.titles.contains("Water the plants"))
    }

    @Test("Joining another home leaves one's own to whoever joined it")
    func ownHomeWithGuests() async throws {
        let (alex, sam) = try await neighbors()
        let kim = try SharingPhone("kim", in: iCloud)
        try sam.phone.setUp(chores: ["Water the plants"], people: ["Sam"])
        try await sam.invite()
        try await kim.openInvitation(from: sam)

        try await sam.openInvitation(from: alex)
        #expect(sam.account.home != nil)
        try kim.addChore("Vacuum")
        try await kim.sync()
        #expect(kim.service.status == .joined)
        #expect(try kim.titles == ["Vacuum", "Water the plants"])
    }

    @Test("Moving to another home ends the membership in the one before")
    func moveHouse() async throws {
        let (alex, sam) = try await neighbors()
        let kim = try SharingPhone("kim", in: iCloud)
        try kim.phone.setUp(chores: ["Feed the cat"], people: ["Kim"])
        try await kim.invite()
        try await sam.openInvitation(from: alex)

        try await sam.openInvitation(from: kim)
        #expect(sam.phone.preferences.homeLink?.ownerName == "kim")
        #expect(try await sam.account.joinedHomes().map(\.ownerName) == ["kim"])
        #expect(try sam.titles == ["Dishes", "Feed the cat", "Laundry"])
    }

    @Test("An invitation that leads nowhere doesn't end what's shared already")
    func deadInvitation() async throws {
        let (alex, sam) = try await neighbors()
        let kim = try SharingPhone("kim", in: iCloud)
        try await sam.openInvitation(from: alex)

        await #expect(throws: CloudSyncError.invitationGone) { try await sam.openInvitation(from: kim) }
        #expect(sam.service.status == .joined)
        #expect(sam.phone.preferences.homeLink?.ownerName == "alex")
        #expect(sam.service.lastSyncErrorMessage == CloudSyncError.invitationGone.localizedDescription)
    }

    @Test("An invitation that couldn't be made leaves nothing behind in iCloud")
    func halfMadeInvitation() async throws {
        let alex = try SharingPhone("alex", in: iCloud)
        try alex.phone.setUp(chores: ["Dishes"])
        alex.account.failure = { $0 == .invite ? .busy(retryAfter: nil) : nil }
        await #expect(throws: CloudSyncError.busy(retryAfter: nil)) { try await alex.invite() }
        #expect(alex.service.status == .notShared)
        #expect(alex.account.home != nil)

        alex.account.failure = { _ in nil }
        alex.relaunch()
        try await alex.sync()
        #expect(alex.account.home == nil)
        #expect(try alex.titles == ["Dishes"])

        try await alex.invite()
        #expect(alex.service.status == .sharing)
        #expect(alex.account.home?.names(of: .chore).count == 1)
    }

    @Test("A new iPhone finds the home its person joined")
    func newPhoneOfGuest() async throws {
        let (alex, sam) = try await neighbors()
        try await sam.openInvitation(from: alex)
        let newPhone = try SharingPhone("sam", in: iCloud)
        try await newPhone.sync()
        #expect(newPhone.service.status == .joined)
        #expect(try newPhone.titles == ["Dishes", "Laundry"])
    }

    @Test("A new iPhone finds the home its person shares")
    func newPhoneOfOwner() async throws {
        let (alex, _) = try await neighbors()
        let newPhone = try SharingPhone("alex", in: iCloud)
        try await newPhone.sync()
        #expect(newPhone.service.status == .sharing)
        #expect(newPhone.phone.preferences.cloudShareURLString == alex.phone.preferences.cloudShareURLString)
        #expect(try newPhone.titles == ["Dishes", "Laundry"])
    }

    @Test("A second iPhone with a home of its own only takes in the shared one when asked")
    func secondPhone() async throws {
        _ = try await neighbors()
        let tablet = try SharingPhone("alex", in: iCloud)
        try tablet.phone.setUp(chores: ["Mow the lawn"], people: ["Alex"])
        try await tablet.sync()
        #expect(tablet.service.status == .notShared)
        #expect(try tablet.titles == ["Mow the lawn"])

        try await tablet.invite()
        #expect(tablet.service.status == .sharing)
        #expect(try tablet.titles == ["Dishes", "Laundry", "Mow the lawn"])
        #expect(try tablet.phone.home?.name == "Our place")
    }

    @Test("A home that someone finished setting up while the app was still looking stays on its own")
    func setUpWhileLooking() async throws {
        _ = try await neighbors()
        let newPhone = try SharingPhone("alex", in: iCloud)
        var looks = 0
        newPhone.account.failure = { request in
            looks += request == .look ? 1 : 0
            // The first look is for a home this person joined, the second one for their own.
            if looks == 2 { newPhone.phone.preferences.hasCompletedOnboarding = true }
            return nil
        }
        try await newPhone.sync()
        #expect(looks == 2)
        #expect(newPhone.service.status == .notShared)
    }

    @Test("Nobody gets an invitation while iCloud can't be used")
    func obstacle() async throws {
        let alex = try SharingPhone("alex", in: iCloud)
        try alex.phone.setUp(chores: ["Dishes"])
        alex.account.problem = .signedOut
        await #expect(throws: CloudSyncError.unavailable(.signedOut)) { try await alex.invite() }
        #expect(alex.service.status == .unavailable(.signedOut))

        alex.account.problem = nil
        await alex.service.checkAvailability()
        #expect(alex.service.status == .notShared)
    }

    /// Alex shares a home with two chores. Sam has a new iPhone.
    private func neighbors() async throws -> (alex: SharingPhone, sam: SharingPhone) {
        let alex = try SharingPhone("alex", in: iCloud)
        try alex.phone.setUp(chores: ["Dishes", "Laundry"])
        try await alex.invite()
        return (alex, try SharingPhone("sam", in: iCloud))
    }
}
