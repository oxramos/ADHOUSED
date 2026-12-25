import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Between finding out that there's a home for them in iCloud and having it on this iPhone.
struct JoiningHome: View {
    @Environment(AppSession.self) private var session
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext
    @State private var isLeaving = false
    @State private var isOffline = false

    private var service: HouseholdCloudSyncService { .shared }

    var body: some View {
        ScrollView {
            if isOffline {
                EmptyStateView(
                    systemImage: "wifi.slash",
                    title: "This iPhone is offline",
                    message: "Your home arrives as soon as you're connected."
                ) {
                    leaveButton
                }
            } else if service.isSyncing {
                EmptyStateView(
                    systemImage: "house.and.flag.fill",
                    title: "Getting your home",
                    message: "The chores are on their way to this iPhone."
                ) {
                    ProgressView()
                }
            } else {
                EmptyStateView(
                    systemImage: "house.and.flag.fill",
                    title: "Your home isn't here yet",
                    message: service.lastSyncErrorMessage ?? "You're in, but the chores didn't arrive yet."
                ) {
                    VStack(spacing: 4) {
                        Button("Try again", action: sync)
                            .buttonStyle(.ad(.primary, size: .large, expands: true))
                        leaveButton
                    }
                }
            }
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .background { ThemedCanvas() }
        .animation(.snappy, value: service.isSyncing)
        .animation(.snappy, value: isOffline)
        .watchesConnection(isOffline: $isOffline)
        .onChange(of: isOffline) {
            if !isOffline { sync() }
        }
    }

    /// Not for a home they share themselves from another iPhone. Leaving that one would end it for everyone.
    @ViewBuilder
    private var leaveButton: some View {
        if preferences.isAcceptedCloudShareParticipant {
            Button("Set up my own home instead", action: leave)
                .buttonStyle(.ad(.quiet, expands: true))
                .disabled(isLeaving)
        }
    }

    private func sync() {
        Task {
            // The service keeps what went wrong, and the message above shows it.
            try? await service.syncWithCloud(in: modelContext)
        }
    }

    private func leave() {
        isLeaving = true
        Task {
            do {
                try await service.leaveSharedHome(in: modelContext)
            } catch {
                session.failure = Failure(title: "You're still in the shared home", message: error.localizedDescription)
            }
            isLeaving = false
        }
    }
}
