import ADHOUSEDCore
import SwiftUI

/// One line of text that's saved when the person is done with it. Left empty, it goes back to what it was.
struct SettingsTextField: View {
    private let title: String
    private let saved: String
    private let save: (String) -> Void
    @State private var text: String
    @FocusState private var isEditing: Bool
    @Environment(\.adhousedTheme) private var theme

    init(_ title: String, text: String, save: @escaping (String) -> Void) {
        self.title = title
        saved = text
        self.save = save
        self.text = text
    }

    var body: some View {
        TextField(title, text: $text)
            .textInputAutocapitalization(.words)
            .submitLabel(.done)
            .focused($isEditing)
            .themeFont(.body, in: theme)
            .adhousedInputField()
            .onChange(of: isEditing) { _, isEditing in
                if !isEditing { finish() }
            }
            .onChange(of: saved) { _, saved in
                // It can also change on another iPhone, but never while someone is typing here.
                if !isEditing { text = saved }
            }
            .onDisappear(perform: finish)
    }

    private func finish() {
        let typed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if typed.isEmpty {
            text = saved
        } else if typed != saved {
            save(typed)
        }
    }
}
