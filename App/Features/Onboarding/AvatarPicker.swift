import ADHOUSEDCore
import SwiftUI

/// The emoji a person goes by.
struct AvatarPicker: View {
    @Binding var selection: String
    @Environment(\.adhousedTheme) private var theme
    @ScaledMetric(relativeTo: .title3) private var emojiSize = 26

    var body: some View {
        let cell = max(48, emojiSize * 1.6)
        LazyVGrid(columns: [GridItem(.adaptive(minimum: cell), spacing: 6)], spacing: 6) {
            ForEach(PersonDraft.emojis, id: \.self) { emoji in
                let isSelected = emoji == selection
                Button {
                    HapticsEngine.shared.playMechanicalTap()
                    withAnimation(.snappy) { selection = emoji }
                } label: {
                    Text(emoji)
                        .font(.system(size: emojiSize))
                        .frame(maxWidth: .infinity, minHeight: cell)
                        .background(isSelected ? theme.accentPrimary.opacity(0.18) : .clear, in: theme.controlShape)
                        .overlay {
                            theme.controlShape.strokeBorder(isSelected ? theme.accentPrimary : .clear, lineWidth: 2)
                        }
                }
                .buttonStyle(.pressableRow)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Avatar")
    }
}
