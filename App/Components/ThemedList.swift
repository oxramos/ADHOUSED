import SwiftUI
import ADHOUSEDCore

extension View {
    /// Lays out a `List` as a scrolling screen of themed cards. Lists give rows native swipe actions,
    /// which VoiceOver also offers as actions.
    func themedList() -> some View {
        listStyle(.plain)
            .scrollContentBackground(.hidden)
            .environment(\.defaultMinListRowHeight, 1)
            .background { ThemedCanvas() }
    }

    /// Removes the system's row background, separator and insets, leaving the screen's margins.
    func themedListRow(top: CGFloat = 5, bottom: CGFloat = 5) -> some View {
        listRowInsets(EdgeInsets(top: top, leading: 18, bottom: bottom, trailing: 18))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}
