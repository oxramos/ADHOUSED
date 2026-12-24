import SwiftUI

extension View {
    /// Asks before a chore is deleted, because its history can't be brought back, and offers to archive it instead.
    func choreDeletionDialog(
        for title: String,
        isPresented: Binding<Bool>,
        onDelete: @escaping () -> Void,
        onArchive: @escaping () -> Void
    ) -> some View {
        confirmationDialog("Delete \(title)?", isPresented: isPresented, titleVisibility: .visible) {
            Button("Delete chore and history", role: .destructive, action: onDelete)
            Button("Archive instead", action: onArchive)
        } message: {
            Text("Its history goes too, and that can't be undone. An archived chore keeps it and can return any time.")
        }
    }
}
