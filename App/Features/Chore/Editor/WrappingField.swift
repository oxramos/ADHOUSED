import SwiftUI

/// A text field that wraps onto more lines when the text gets long. Return finishes it instead of adding a line.
struct WrappingField: View {
    private let title: String
    @Binding private var text: String
    private let prompt: String
    private let onReturn: () -> Void
    private let onList: (([String]) -> Void)?

    /// - Parameter onList: Takes the lines of a pasted list, or both halves of a text that was split with Return.
    ///   Without it they stay together.
    init(
        _ title: String,
        text: Binding<String>,
        prompt: String,
        onReturn: @escaping () -> Void,
        onList: (([String]) -> Void)? = nil
    ) {
        self.title = title
        _text = text
        self.prompt = prompt
        self.onReturn = onReturn
        self.onList = onList
    }

    var body: some View {
        TextField(title, text: $text, prompt: Text(prompt), axis: .vertical)
            // Otherwise VoiceOver may read the example instead of the name of the field.
            .accessibilityLabel(title)
            .onSubmit(onReturn)
            // A field that can wrap takes Return as a new line.
            .onChange(of: text) { _, newText in
                guard newText.contains(where: \.isNewline) else { return }
                let lines = newText.split(whereSeparator: \.isNewline).map(String.init)
                if lines.count > 1, let onList {
                    onList(lines)
                } else {
                    text = lines.joined(separator: " ")
                    onReturn()
                }
            }
    }
}
