import ADHOUSEDCore
import SwiftUI

/// One of several short choices. When large text doesn't fit in a chip, it becomes a full-width button that wraps.
struct ChoiceChip: View {
    private let title: String
    private let spokenTitle: String
    private let systemImage: String?
    private let isChosen: Bool
    private let tint: Color?
    private let choose: () -> Void

    /// - Parameter spokenTitle: What VoiceOver says when the title has an abbreviation or an emoji in it.
    init(
        _ title: String,
        spokenTitle: String? = nil,
        systemImage: String? = nil,
        isChosen: Bool,
        tint: Color? = nil,
        choose: @escaping () -> Void
    ) {
        self.title = title
        self.spokenTitle = spokenTitle ?? title
        self.systemImage = systemImage
        self.isChosen = isChosen
        self.tint = tint
        self.choose = choose
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            button { Chip(title, systemImage: systemImage, isSelected: isChosen, tint: tint) }
                .buttonStyle(.plain)
            button {
                if isChosen {
                    Label(title, systemImage: "checkmark")
                } else {
                    Text(title)
                }
            }
            .buttonStyle(.ad(isChosen ? .primary : .secondary, expands: true, tint: tint))
        }
    }

    private func button(@ViewBuilder label: () -> some View) -> some View {
        Button {
            HapticsEngine.shared.playMechanicalTap()
            withAnimation(.snappy, choose)
        } label: {
            label()
        }
        .accessibilityLabel(spokenTitle)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

/// Lays choices out line by line.
struct ChoiceFlow<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        FlowChipLayout(horizontalSpacing: 8, verticalSpacing: 2) { content }
    }
}
