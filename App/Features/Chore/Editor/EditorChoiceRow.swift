import ADHOUSEDCore
import SwiftUI

/// One of a few choices, with a line that says what it means. For choices that need a word of explanation.
struct EditorChoiceRow: View {
    let title: String
    let explanation: String
    var systemImage: String?
    let isChosen: Bool
    let choose: () -> Void
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button {
            guard !isChosen else { return }
            HapticsEngine.shared.playMechanicalTap()
            withAnimation(.snappy, choose)
        } label: {
            RowOrColumn(alignment: .firstTextBaseline, spacing: 12, columnSpacing: 4) {
                Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                    .imageScale(.large)
                    .foregroundStyle(isChosen ? theme.accentInk : theme.secondaryInk)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .themeFont(.bodyStrong, in: theme)
                        .foregroundStyle(theme.primaryInk)
                    Text(explanation)
                        .themeFont(.caption, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                // The largest text needs the room more than the picture does.
                if let systemImage, !dynamicTypeSize.isAccessibilitySize {
                    Image(systemName: systemImage)
                        .foregroundStyle(isChosen ? theme.accentInk : theme.secondaryInk)
                        .accessibilityHidden(true)
                }
            }
            .themeFont(.body, in: theme)
            .padding(.vertical, 10)
            .frame(minHeight: 44)
        }
        .buttonStyle(.pressableRow)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
