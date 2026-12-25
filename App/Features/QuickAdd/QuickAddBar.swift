import ADHOUSEDCore
import SwiftUI

/// Sits on top of the keyboard: catalog chores that fit what's being typed, and the button to add it.
struct QuickAddBar: View {
    let entry: QuickAddEntry
    let onUse: (StarterChoreTemplate) -> Void
    let onAdd: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 6) {
            // Large type needs more room than there is above the keyboard, so there they scroll with the rest.
            if !entry.suggestions.isEmpty, !dynamicTypeSize.isAccessibilitySize {
                QuickAddSuggestions(templates: entry.suggestions, onUse: onUse)
                    .transition(.opacity)
            }
            Button(entry.draft.firstDue == .justDone ? "Add as done" : "Add chore", action: onAdd)
                .buttonStyle(.ad(.primary, size: .large, expands: true))
                .disabled(entry.isEmpty)
                .padding(.horizontal, 18)
        }
        .padding(.top, 8)
        .padding(.bottom, 10)
    }
}

/// Catalog chores that fit the typed words. Tapping one fills in everything the catalog knows about it.
struct QuickAddSuggestions: View {
    let templates: [StarterChoreTemplate]
    let onUse: (StarterChoreTemplate) -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            ChipFlow { buttons }
        } else {
            ScrollView(.horizontal) {
                HStack(spacing: 8) { buttons }
            }
            .contentMargins(.horizontal, 18, for: .scrollContent)
            .scrollIndicators(.hidden)
        }
    }

    private var buttons: some View {
        ForEach(templates) { template in
            ChipButton(template.title, systemImage: "arrow.up.left") { onUse(template) }
                .accessibilityHint("Fills in this chore from the catalog")
        }
    }
}
