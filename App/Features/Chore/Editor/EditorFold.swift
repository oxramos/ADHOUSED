import ADHOUSEDCore
import SwiftUI

/// A part of the editor that stays out of the way until it's wanted. Closed or open, its row shows what it's set to.
/// The content brings its own side margins, as settings rows do.
struct EditorFold<Content: View>: View {
    let title: String
    let value: String
    let systemImage: String
    @Binding var isOpen: Bool
    @ViewBuilder let content: Content
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy) { isOpen.toggle() }
            } label: {
                SettingsRowLayout(title, value: value, icon: .symbol(systemImage)) {
                    Image(systemName: "chevron.down")
                        .imageScale(.small)
                        .foregroundStyle(theme.secondaryInk)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(.pressableRow)
            .accessibilityHint(isOpen ? "Closes this part" : "Opens this part")
            if isOpen {
                content
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
                    .padding(.bottom, 16)
                    .transition(.opacity)
            }
        }
    }
}
