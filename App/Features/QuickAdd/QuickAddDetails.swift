import ADHOUSEDCore
import SwiftUI

/// What was understood, as chips that are also menus. Filled chips were typed or picked, the others are a good guess.
struct QuickAddDetails: View {
    @Binding var entry: QuickAddEntry
    let home: HouseholdSnapshot
    let onMoreOptions: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ChipFlow {
            ForEach(entry.draft.shownDetails(isShared: home.isShared), id: \.self, content: menu)
            ChipButton("More options", systemImage: "slider.horizontal.3", action: onMoreOptions)
        }
    }

    private func menu(for detail: QuickAddDraft.Detail) -> some View {
        Menu {
            QuickAddDetailMenu(detail: detail, entry: $entry, home: home)
        } label: {
            if dynamicTypeSize.isAccessibilitySize {
                QuickAddDetailRow(detail: detail, draft: entry.draft)
            } else {
                Chip(
                    entry.draft.summary(of: detail),
                    systemImage: entry.draft.symbolName(of: detail),
                    isSelected: entry.draft.stated.contains(detail),
                    showsMenuIndicator: true
                )
            }
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .accessibilityLabel(detail.title)
        .accessibilityValue(entry.draft.summary(of: detail))
        // With Voice Control people say what they see, which is the value.
        .accessibilityInputLabels([entry.draft.summary(of: detail), detail.title])
    }
}

/// At the largest text sizes a chip would cut its words off, so every detail gets a row of its own.
private struct QuickAddDetailRow: View {
    let detail: QuickAddDraft.Detail
    let draft: QuickAddDraft
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(detail.title)
                .themeFont(.caption, in: theme)
                .foregroundStyle(theme.secondaryInk)
            Text(draft.summary(of: detail))
                .themeFont(.bodyStrong, in: theme)
                .foregroundStyle(theme.primaryInk)
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .adhousedInputField()
        .contentShape(Rectangle())
    }
}
