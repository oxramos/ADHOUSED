import ADHOUSEDCore
import SwiftData
import SwiftUI

/// For someone whose home is in the app already: how to get in, instead of setting up a second one.
struct InvitedPage: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.adhousedTheme) private var theme
    @State private var isLooking = false
    @State private var answer: String?

    private var service: HouseholdCloudSyncService { .shared }

    /// Why the home isn't here: what looking for it came to, or what went wrong when they opened the link.
    private var reason: String? {
        isLooking ? nil : answer ?? service.lastSyncErrorMessage
    }

    var body: some View {
        OnboardingPage(
            step: .invited,
            title: "Join your home",
            message: "Someone sent you a link. It brings the home and its chores to this iPhone.",
            main: OnboardingAction(
                title: isLooking ? "Looking for your home" : "I opened the link",
                isEnabled: !isLooking,
                perform: look
            )
        ) {
            if case .unavailable(let obstacle) = service.status {
                ObstacleNotice(obstacle: obstacle, isShared: false, onRetry: look)
            } else if let reason {
                NoticeCard(systemImage: "link", title: "Your home isn't here yet", message: reason)
            }
            NumberedSteps(steps: [
                "Find the message with the invitation. The link in it starts with icloud.com.",
                "Tap the link on this iPhone, then tap Open.",
                "ADHOUSED opens and your home is there."
            ])
            copy
        }
        .animation(.snappy, value: reason)
        .onChange(of: service.lastSyncErrorMessage) {
            // They opened the link again, so an earlier answer doesn't count anymore.
            answer = nil
        }
        .onChange(of: reason) {
            // It appears above the button they tapped, where VoiceOver wouldn't come across it.
            if let reason { AccessibilityNotification.Announcement(reason).post() }
        }
        .task(id: scenePhase) {
            if scenePhase == .active { await service.checkAvailability() }
        }
    }

    private var copy: some View {
        SettingsSection("Got a file instead?") {
            VStack(alignment: .leading, spacing: 10) {
                Text("A file that ends in .adhoused is a copy of a home. It works without iCloud, but changes don't travel between your iPhones.")
                    .themeFont(.body, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
                OpenHomeCopyButton()
            }
            .adCard()
        }
    }

    /// Opening the link is all it takes when everything goes well. This is for when it didn't.
    private func look() {
        isLooking = true
        Task {
            do {
                await service.checkAvailability()
                try await service.syncWithCloud(in: modelContext)
                answer = "Tap the link in the message once more. If nothing happens, ask for a new invitation."
            } catch is CancellationError {
                // They opened the link just now, and joining comes first.
            } catch {
                answer = error.localizedDescription
            }
            isLooking = false
        }
    }
}
