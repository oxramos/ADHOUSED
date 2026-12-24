import ADHOUSEDCore
import SwiftData
import SwiftUI

extension View {
    /// Pulling down fetches what changed on the other iPhones, in homes that share chores through iCloud.
    func syncsOnPull() -> some View {
        modifier(SyncsOnPull())
    }
}

private struct SyncsOnPull: ViewModifier {
    @State private var failure: String?
    @Environment(\.modelContext) private var modelContext
    @Environment(ADHOUSEDPreferences.self) private var preferences

    func body(content: Content) -> some View {
        Group {
            if preferences.sharesHome {
                content.refreshable { await sync() }
            } else {
                content
            }
        }
        .alert("Your home didn't sync", isPresented: isShowingFailure, presenting: failure) { _ in
            Button("OK", role: .cancel) {}
        } message: { failure in
            Text(failure)
        }
    }

    private func sync() async {
        do {
            try await HouseholdCloudSyncService.shared.syncWithCloud(in: modelContext)
        } catch is CancellationError {
            // Letting go early isn't a problem worth mentioning.
        } catch {
            failure = error.localizedDescription
        }
    }

    private var isShowingFailure: Binding<Bool> {
        Binding { failure != nil } set: { if !$0 { failure = nil } }
    }
}
