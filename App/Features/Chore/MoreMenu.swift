import ADHOUSEDCore
import SwiftUI

/// Three dots at the end of a row, for what is rarely needed there.
struct MoreMenu<Items: View>: View {
    private let title: String
    private let items: Items

    /// - Parameter title: What VoiceOver calls it.
    init(_ title: String, @ViewBuilder items: () -> Items) {
        self.title = title
        self.items = items()
    }

    var body: some View {
        Menu {
            items
        } label: {
            // Set on the label alone, so the items in the menu keep their titles.
            Label(title, systemImage: "ellipsis").labelStyle(.iconOnly)
        }
        .menuStyle(.button)
        .buttonStyle(.ad(.quiet, size: .small))
    }
}
