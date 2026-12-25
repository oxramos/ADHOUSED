import ADHOUSEDCore
import CloudKit
import SwiftData
import SwiftUI

/// Sharing the home with other iPhones: inviting people, who's in, how recent the last sync is, and the way out.
///
/// It appears in its own sheet and can be a page in Settings, so whatever shows it adds the title and `.undoToast()`.
struct SharingContent: View {
    static let introducedInKey = "sharing.introducedIn"

    let home: HouseholdSnapshot

    @Environment(AppSession.self) private var session
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.adhousedTheme) private var theme

    @State private var isOffline = false
    @State private var isPreparing = false
    @State private var isEnding = false
    @State private var problem: SharingProblem?
    @State private var item: ShareItem?
    /// Whose home the person last said who they are in, so that joining another one asks again.
    @AppStorage(SharingContent.introducedInKey) private var introducedIn = ""

    private var service: HouseholdCloudSyncService { .shared }

    var body: some View {
        List {
            notices
            switch service.status {
            case .notShared:
                InvitationCard(isPreparing: isPreparing, isOffline: isOffline, onInvite: invite)
                    .themedListRow(top: 12)
                copySection
            case .joined where asksWhoYouAre:
                WhoAreYouCard(people: home.members.filter(\.stillExists), onChoose: introduce, onAdd: addMe)
                    .themedListRow(top: 12)
            case .joined, .sharing:
                sharedHome
            case .unavailable:
                // A home stays shared while iCloud can't be used. The notice says what's wrong.
                if preferences.sharesHome { sharedHome }
                copySection
            }
        }
        .themedList()
        .animation(.snappy, value: service.status)
        .animation(.snappy, value: service.people)
        .animation(.snappy, value: isOffline)
        .animation(.snappy, value: problem)
        .watchesConnection(isOffline: $isOffline)
        .onChange(of: isOffline) {
            problem = nil
            // The notice promised that changes reach the others once this iPhone is connected again.
            if !isOffline, preferences.sharesHome { syncNow() }
        }
        .onChange(of: problem) {
            // It appears above the button they tapped, where VoiceOver wouldn't come across it.
            if let problem { AccessibilityNotification.Announcement("\(problem.title). \(problem.message)").post() }
        }
        .task(id: moment) {
            guard moment.isActive else { return }
            await service.checkAvailability()
            if moment.sharesHome { await service.refreshPeople() }
        }
        .sheet(item: $item) { item in
            ShareSheet(item: item)
                .ignoresSafeArea()
                .presentationDetents([.medium, .large])
        }
    }

    // MARK: - What's in the way

    @ViewBuilder
    private var notices: some View {
        if isOffline {
            NoticeCard(
                systemImage: "wifi.slash",
                title: "This iPhone is offline",
                message: preferences.sharesHome
                    ? "Changes are saved here and reach the others once you're connected."
                    : "Inviting someone needs an internet connection."
            )
            .themedListRow(top: 12)
        } else if case .unavailable(let obstacle) = service.status {
            ObstacleNotice(obstacle: obstacle, isShared: preferences.sharesHome) {
                Task { await service.checkAvailability() }
            }
            .themedListRow(top: 12)
        } else if service.status == .notShared, let reason = service.lastSyncErrorMessage {
            // Whoever shared the home stopped, or an invitation didn't work.
            NoticeCard(
                systemImage: "exclamationmark.icloud.fill",
                title: "Your home isn't shared right now",
                message: reason
            )
            .themedListRow(top: 12)
        }
        if let problem, problem.cause == .inviting {
            notice(about: problem).themedListRow(top: 12)
        }
    }

    private func notice(about problem: SharingProblem) -> some View {
        NoticeCard(
            systemImage: "exclamationmark.triangle.fill",
            title: problem.title,
            message: problem.message,
            onDismiss: { self.problem = nil }
        )
    }

    // MARK: - A shared home

    /// Whether the home lives in someone else's iCloud.
    private var isJoined: Bool {
        switch service.status {
        case .joined: true
        case .sharing, .notShared: false
        case .unavailable: preferences.isAcceptedCloudShareParticipant
        }
    }

    @ViewBuilder
    private var sharedHome: some View {
        SharedHomeCard(people: service.people, isJoined: isJoined, isPreparing: isPreparing, onInvite: invite)
            .themedListRow(top: 12)

        if !service.people.isEmpty {
            SectionHeading("Who's in").themedListRow(top: 21, bottom: 3)
            ForEach(service.people) { SharedPersonRow(person: $0).themedListRow() }
            Text(isJoined
                ? "Anyone who has the link can join."
                : "Anyone who has the link can join. If it reached the wrong person, stop sharing and send a new one.")
                .themeFont(.caption, in: theme)
                .foregroundStyle(theme.secondaryInk)
                .themedListRow()
        }

        SectionHeading("Sync").themedListRow(top: 21, bottom: 3)
        SyncCard(
            lastSyncedAt: service.lastSyncedAt,
            isSyncing: service.isSyncing,
            isPossible: !isOffline && service.obstacle == nil,
            problem: service.lastSyncErrorMessage,
            onSync: syncNow
        )
        .themedListRow()

        VStack(spacing: 10) {
            if let problem, problem.cause == .ending { notice(about: problem) }
            EndSharingButton(isJoined: isJoined, isEnding: isEnding, onEnd: endSharing)
        }
        .themedListRow(top: 21, bottom: 21)
    }

    /// iCloud isn't the only way: a home can also travel as a file.
    @ViewBuilder
    private var copySection: some View {
        SectionHeading("Without iCloud").themedListRow(top: 21, bottom: 3)
        VStack(alignment: .leading, spacing: 14) {
            Text("Send a copy of your home as a file. Changes made later don't travel with it.")
                .themeFont(.body, in: theme)
                .foregroundStyle(theme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 4) {
                Button("Send a copy", action: sendCopy)
                    .buttonStyle(.ad(.secondary, expands: true))
                OpenHomeCopyButton()
            }
        }
        .adCard()
        .themedListRow(bottom: 21)
    }

    // MARK: - Actions

    private func invite() {
        guard !isPreparing else { return }
        problem = nil
        if preferences.sharesHome, let link = preferences.cloudShareURLString.flatMap(URL.init(string:)) {
            item = .invitation(link)
            return
        }
        guard let household = home.household else {
            problem = SharingProblem(
                cause: .inviting,
                title: "There's nothing to share yet",
                message: "Add a chore first, then invite people."
            )
            return
        }
        isPreparing = true
        AccessibilityNotification.Announcement("Getting the link ready").post()
        Task {
            await prepareInvitation(to: household)
            isPreparing = false
        }
    }

    private func prepareInvitation(to household: Household) async {
        let message: String
        do {
            let (share, _) = try await service.prepareHouseholdCloudShare(
                for: household,
                tasks: modelContext.fetch(FetchDescriptor<ChoreTask>()),
                members: modelContext.fetch(FetchDescriptor<HouseholdMember>())
            )
            if let link = share.url {
                item = .invitation(link)
                return
            }
            message = "iCloud didn't send a link. Try again in a moment."
        } catch is CancellationError {
            // They opened someone else's invitation just now, and joining comes first.
            return
        } catch {
            message = error.localizedDescription
        }
        problem = SharingProblem(cause: .inviting, title: "The invitation isn't ready", message: message)
    }

    private func syncNow() {
        Task {
            // The service keeps what went wrong, and the card shows it.
            try? await service.syncWithCloud(in: modelContext)
        }
    }

    private func endSharing() {
        isEnding = true
        problem = nil
        Task {
            do {
                if isJoined {
                    try await service.leaveSharedHome(in: modelContext)
                } else {
                    try await service.stopSharing(in: modelContext)
                }
            } catch {
                problem = SharingProblem(
                    cause: .ending,
                    title: "This home is still shared",
                    message: error.localizedDescription
                )
            }
            isEnding = false
        }
    }

    private func sendCopy() {
        session.attempt { item = .copy(try HomeCopy.write(from: modelContext)) }
    }

    // MARK: - Who holds this iPhone

    private var asksWhoYouAre: Bool {
        introducedIn != preferences.cloudShareZoneOwnerName ?? ""
    }

    private func introduce(as person: HouseholdMember) {
        session.usePhone(as: person, in: modelContext, onUndo: askAgain)
        rememberIntroduction()
    }

    private func addMe(_ me: PersonDraft) {
        if session.addMe(me, to: home, in: modelContext, onUndo: askAgain) { rememberIntroduction() }
    }

    private func rememberIntroduction() {
        withAnimation(.snappy) { introducedIn = preferences.cloudShareZoneOwnerName ?? "" }
    }

    private func askAgain() {
        introducedIn = ""
    }

    // MARK: - Staying current

    /// Whenever part of this changes, iCloud is asked again whether it can be used and who's in.
    private struct Moment: Equatable {
        let isActive: Bool
        let isOffline: Bool
        let sharesHome: Bool
        let lastSyncedAt: Date?
    }

    private var moment: Moment {
        Moment(
            isActive: scenePhase == .active,
            isOffline: isOffline,
            sharesHome: preferences.sharesHome,
            lastSyncedAt: service.lastSyncedAt
        )
    }
}

/// Something that didn't work, and what to do about it.
private struct SharingProblem: Equatable {
    /// What the person wanted to do. The notice appears next to the button for it.
    enum Cause { case inviting, ending }

    let cause: Cause
    let title: String
    let message: String
}
