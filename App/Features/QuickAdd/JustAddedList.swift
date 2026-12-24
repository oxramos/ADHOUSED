import ADHOUSEDCore
import SwiftUI

/// The chores added since quick add opened, newest first. Each one can still be taken back.
struct JustAddedList: View {
    let chores: [AddedChore]
    let onUndo: (AddedChore) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeading("Just added", count: chores.count > 1 ? chores.count : nil)
            VStack(spacing: 0) {
                ForEach(chores) { chore in
                    JustAddedRow(chore: chore) { onUndo(chore) }
                }
            }
            .adCard(padding: 6, compact: true)
        }
    }
}

private struct JustAddedRow: View {
    let chore: AddedChore
    let onUndo: () -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 22))
                .foregroundStyle(theme.freshInk)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                SalientText(chore.title, style: .bodyStrong)
                MetaLine(chore.facts)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            Button("Undo", action: onUndo)
                .buttonStyle(.ad(.quiet, size: .small))
                .accessibilityLabel("Undo adding \(chore.title)")
        }
        .padding(.leading, 8)
        .padding(.vertical, 2)
    }
}
