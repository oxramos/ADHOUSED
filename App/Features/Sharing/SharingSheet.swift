import ADHOUSEDCore
import SwiftUI

/// Sharing the home with someone else's iPhone.
struct SharingSheet: View {
    let home: HouseholdSnapshot
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            SharingContent(home: home)
                .navigationTitle("Share this home")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .close) { dismiss() }
                    }
                }
        }
        .undoToast()
    }
}
