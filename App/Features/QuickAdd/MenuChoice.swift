import SwiftUI

/// One of several choices in a menu, with a check mark on the current one. Unlike a `Picker` it lets the choices be
/// spread over submenus.
struct MenuChoice<Value: Equatable>: View {
    let title: String
    let explanation: String?
    let systemImage: String?
    let value: Value
    @Binding var selection: Value

    init(
        _ title: String,
        explanation: String? = nil,
        systemImage: String? = nil,
        value: Value,
        selection: Binding<Value>
    ) {
        self.title = title
        self.explanation = explanation
        self.systemImage = systemImage
        self.value = value
        _selection = selection
    }

    var body: some View {
        Toggle(isOn: isCurrent) {
            if let systemImage {
                Label(title, systemImage: systemImage)
            } else {
                Text(title)
            }
            if let explanation { Text(explanation) }
        }
    }

    /// Choosing the current one again keeps it.
    private var isCurrent: Binding<Bool> {
        Binding { selection == value } set: { _ in selection = value }
    }
}
