import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Writes the home to a file and opens the share sheet, where it can be saved to Files or sent to someone.
struct SaveHomeCopyButton: View {
    let kind: ActionButtonStyle.Kind
    @State private var item: ShareItem?
    @Environment(AppSession.self) private var session
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        Button("Save a copy") {
            session.attempt { item = .copy(try HomeCopy.write(from: modelContext)) }
        }
        .buttonStyle(.ad(kind, expands: true))
        .sheet(item: $item) { item in
            ShareSheet(item: item)
                .ignoresSafeArea()
                .presentationDetents([.medium, .large])
        }
    }
}
