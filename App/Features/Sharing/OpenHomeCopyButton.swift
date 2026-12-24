import ADHOUSEDCore
import SwiftUI

/// Picks a copy of a home that someone sent. Asks before anything is merged.
struct OpenHomeCopyButton: View {
    @Environment(AppSession.self) private var session
    @State private var isChoosing = false
    @State private var copy: IncomingBackup?

    var body: some View {
        Button("Open a copy") { isChoosing = true }
            .buttonStyle(.ad(.quiet, expands: true))
            .fileImporter(isPresented: $isChoosing, allowedContentTypes: HomeCopy.contentTypes) { result in
                Task {
                    // The question can't appear while the file browser is still closing.
                    try? await Task.sleep(for: .milliseconds(500))
                    session.attempt { copy = IncomingBackup(url: try result.get()) }
                }
            }
            .modifier(BackupImportPrompt(backup: $copy))
    }
}
