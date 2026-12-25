import ADHOUSEDCore
import SwiftUI

/// Stops sharing, or leaves a home someone else shares. A new invitation is the only way back, so it asks first.
struct EndSharingButton: View {
    let isJoined: Bool
    let isEnding: Bool
    let onEnd: () -> Void
    @State private var isAsking = false

    var body: some View {
        Button(title) { isAsking = true }
            .buttonStyle(.ad(.destructive, expands: true))
            .disabled(isEnding)
            .confirmationDialog(
                isJoined ? "Leave this home?" : "Stop sharing this home?",
                isPresented: $isAsking,
                titleVisibility: .visible
            ) {
                Button(isJoined ? "Leave" : "Stop sharing", role: .destructive, action: onEnd)
            } message: {
                Text(isJoined
                    ? "The chores stay on this iPhone but no longer follow the others. To come back, you need the invitation again."
                    : "Everyone keeps the chores on their own iPhone, but they no longer follow each other. To share again, you send a new invitation.")
            }
    }

    private var title: String {
        if isEnding { return isJoined ? "Leaving" : "Stopping" }
        return isJoined ? "Leave this home" : "Stop sharing"
    }
}
