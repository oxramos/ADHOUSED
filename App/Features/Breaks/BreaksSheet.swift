import ADHOUSEDCore
import SwiftUI

struct BreaksSheet: View {
    let home: HouseholdSnapshot
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            BreaksContent(home: home)
                .navigationTitle("Take a break")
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
