import ADHOUSEDCore
import SwiftUI

struct PersonColorPicker: View {
    @Binding private var selection: String
    /// The choices, together with the color the person came with if it isn't one of them.
    @State private var colors: [PersonColor]

    init(selection: Binding<String>) {
        _selection = selection
        let current = selection.wrappedValue
        let isKnown = PersonColor.choices.contains { $0.hex == current }
        colors = (isKnown ? [] : [PersonColor(hex: current, name: "Original color")]) + PersonColor.choices
    }

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 48), spacing: 6)], spacing: 6) {
            ForEach(colors) { color in
                let isChosen = color.hex == selection
                Button {
                    HapticsEngine.shared.playMechanicalTap()
                    withAnimation(.snappy) { selection = color.hex }
                } label: {
                    Circle()
                        .fill(Color(hex: color.hex))
                        .frame(width: 32, height: 32)
                        .chosenMark(isChosen, cornerRadius: 16, showsCheckMark: false)
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.pressableRow)
                .accessibilityLabel(color.name)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Color")
    }
}
