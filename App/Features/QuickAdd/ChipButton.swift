import ADHOUSEDCore
import SwiftUI

/// A chip to tap. At the largest text sizes, where a chip would cut its words off, it's a full-width button instead.
struct ChipButton: View {
    let title: String
    let systemImage: String
    let isSelected: Bool
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(_ title: String, systemImage: String, isSelected: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.isSelected = isSelected
        self.action = action
    }

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            Button(title, systemImage: systemImage, action: action)
                .buttonStyle(.ad(.secondary, expands: true))
        } else {
            Button(action: action) {
                Chip(title, systemImage: systemImage, isSelected: isSelected)
            }
            .buttonStyle(.plain)
        }
    }
}

/// Lays chips out line by line, or below each other at the largest text sizes.
struct ChipFlow<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(FlowChipLayout(horizontalSpacing: 8, verticalSpacing: 2))
        layout { content }
    }
}
