import ADHOUSEDCore
import SwiftUI

/// The one field of quick add. The icon follows what's being typed.
struct QuickAddField: View {
    @Binding var text: String
    let draft: QuickAddDraft
    let isTyping: FocusState<Bool>.Binding
    let onSubmit: () -> Void
    @Environment(\.adhousedTheme) private var theme
    @ScaledMetric(relativeTo: .title3) private var iconSize: CGFloat = 22

    var body: some View {
        HStack(spacing: 10) {
            ChoreGlyph(
                iconSymbol: draft.iconSymbol,
                color: text.isEmpty ? theme.secondaryInk : theme.roomInk(for: draft.room),
                size: iconSize
            )
            TextField(
                "What needs doing?",
                text: $text,
                prompt: Text("What needs doing?").foregroundStyle(theme.secondaryInk),
                axis: .vertical
            )
            .themeFont(.sectionTitle, in: theme)
            .lineLimit(1...5)
            .submitLabel(.done)
            .onSubmit(onSubmit)
            .focused(isTyping)

            if !text.isEmpty {
                Button("Clear", systemImage: "xmark.circle.fill") { text = "" }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(theme.secondaryInk)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                    // The target reaches past the field's own margins, so the text keeps its room.
                    .padding(.vertical, -10)
                    .padding(.trailing, -12)
            }
        }
        .adhousedInputField()
        .contentShape(Rectangle())
        .onTapGesture { isTyping.wrappedValue = true }
    }
}
