import ADHOUSEDCore
import SwiftUI

/// A step after the first, with its number and a menu to move, split or delete it.
struct EditorStepRow<Field: View>: View {
    let number: Int
    let isLast: Bool
    /// Moves the step up (-1) or down (1).
    let move: (Int) -> Void
    /// Splits the step into smaller ones, or `nil` where that isn't possible.
    let breakDown: (() -> Void)?
    let delete: () -> Void
    @ViewBuilder let field: Field
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    numeral
                    Spacer(minLength: 0)
                    menu
                }
                styledField
            }
        } else {
            HStack(spacing: 8) {
                numeral
                styledField
                menu
            }
        }
    }

    private var numeral: some View {
        Text("\(number)")
            .themeFont(.bodyStrong, in: theme)
            .foregroundStyle(theme.accentInk)
            .monospacedDigit()
            .accessibilityHidden(true)
    }

    private var styledField: some View {
        field
            .themeFont(.body, in: theme)
            .submitLabel(.next)
            .adhousedInputField()
    }

    private var menu: some View {
        MoreMenu("Options for step \(number)") {
            if let breakDown {
                Button("Make it smaller", systemImage: "scissors", action: breakDown)
            }
            Button("Move up", systemImage: "arrow.up") { move(-1) }
            if !isLast {
                Button("Move down", systemImage: "arrow.down") { move(1) }
            }
            Button("Delete", systemImage: "trash", role: .destructive, action: delete)
        }
    }
}
