import ADHOUSEDCore
import SwiftUI

/// For an avatar that isn't among the choices. Keeps the last emoji or letter that was typed.
struct TypedAvatarField: View {
    @Binding private var avatar: String
    @State private var text: String
    @Environment(\.adhousedTheme) private var theme

    init(avatar: Binding<String>) {
        _avatar = avatar
        text = Self.isChoice(avatar.wrappedValue) ? "" : avatar.wrappedValue
    }

    var body: some View {
        TextField("Another avatar", text: $text, prompt: Text("Or type an emoji or a letter"))
            .autocorrectionDisabled()
            .textInputAutocapitalization(.characters)
            .submitLabel(.done)
            .themeFont(.body, in: theme)
            .adhousedInputField()
            .onChange(of: text) { _, typed in
                guard let last = typed.last(where: { !$0.isWhitespace }).map(String.init) else { return }
                if typed != last { text = last }
                if avatar != last { avatar = last }
            }
            .onChange(of: avatar) { _, avatar in
                if Self.isChoice(avatar) { text = "" }
            }
    }

    private static func isChoice(_ avatar: String) -> Bool {
        PersonDraft.emojis.contains(avatar)
    }
}
