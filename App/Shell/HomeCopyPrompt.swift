import ADHOUSEDCore
import SwiftData
import SwiftUI

/// A copy of a home that someone opened with ADHOUSED, waiting for them to say what to do with it.
struct IncomingHomeCopy {
    let url: URL

    var name: String { url.deletingPathExtension().lastPathComponent }
}

/// Asks before a copy becomes part of the home, and says how it went.
struct HomeCopyPrompt: ViewModifier {
    @Binding var copy: IncomingHomeCopy?
    @State private var isAdded = false
    @Environment(AppSession.self) private var session
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext

    func body(content: Content) -> some View {
        content
            .alert(
                preferences.hasCompletedOnboarding ? "Add this copy to your home?" : "Use this copy as your home?",
                isPresented: Binding(get: { copy != nil }, set: { if !$0 { copy = nil } }),
                presenting: copy
            ) { copy in
                Button(preferences.hasCompletedOnboarding ? "Add" : "Use it") { add(copy) }
                Button("Cancel", role: .cancel) {}
            } message: { copy in
                Text(preferences.hasCompletedOnboarding
                    ? "Everything in “\(copy.name)” joins what you have, and nothing goes away. If a chore is in both, the newer version stays."
                    : "Everything in “\(copy.name)” will be on this iPhone, including its history.")
            }
            .alert("The copy is part of your home now", isPresented: $isAdded) {
                Button("OK") {}
            }
    }

    private func add(_ copy: IncomingHomeCopy) {
        // On a new iPhone the home appears right away, which says enough.
        let hadHome = preferences.hasCompletedOnboarding
        do {
            try HouseholdCloudSyncService.shared.importHome(from: copy.url, in: modelContext)
            isAdded = hadHome
        } catch {
            session.failure = Failure(title: "That copy wasn't added", saving: error)
        }
    }
}
