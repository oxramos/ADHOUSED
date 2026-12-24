import ADHOUSEDCore
import SwiftUI

/// Turns any emoji from the keyboard into an icon, as soon as it's typed.
struct AnyEmojiField: View {
    let onPick: (String) -> Void
    @State private var text = ""
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Any emoji", text: $text, prompt: Text("Any other emoji"))
                .themeFont(.body, in: theme)
                .autocorrectionDisabled()
                .adhousedInputField()
                .onChange(of: text) { _, typed in
                    if let emoji = typed.last(where: \.isEmoji) { onPick("emoji:\(emoji)") }
                }
            SettingsNote("Switch to the emoji keyboard and tap the one you like.")
        }
    }
}

private extension Character {
    /// Digits and some signs are emoji too, but only when they are meant to look like one.
    var isEmoji: Bool {
        guard let first = unicodeScalars.first?.properties else { return false }
        return first.isEmojiPresentation || (first.isEmoji && unicodeScalars.contains("\u{FE0F}"))
    }
}
