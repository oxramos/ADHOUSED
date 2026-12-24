import ADHOUSEDCore
import SwiftUI

/// The name and avatar of someone new.
struct PersonFields: View {
    @Binding var person: PersonDraft
    /// The iPhone can fill in the name of the person holding it, but not anyone else's.
    let isOwner: Bool
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Name", text: $person.name, prompt: Text(isOwner ? "Your name" : "Their name"))
                .textContentType(isOwner ? .givenName : nil)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .themeFont(.body, in: theme)
                .adhousedInputField()
            AvatarPicker(selection: $person.emoji)
        }
    }
}
