import ADHOUSEDCore
import SwiftUI

/// Says where new steps came from, and offers a way back.
struct SuggestedStepsNote: View {
    let onTryAgain: () -> Void
    let onUndo: () -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Label("Suggested by Apple Intelligence. Change what doesn't fit.", systemImage: "sparkles")
                .themeFont(.caption, in: theme)
                .foregroundStyle(theme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 4) {
                Button("Try again", action: onTryAgain)
                Button("Undo", action: onUndo)
            }
            .buttonStyle(.ad(.quiet, size: .small))
            // Lines the text of the buttons up with the text above.
            .padding(.leading, -10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
