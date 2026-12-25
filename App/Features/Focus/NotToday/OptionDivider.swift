import ADHOUSEDCore
import SwiftUI

/// The line between two options on the same card.
struct OptionDivider: View {
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        theme.hairline
            .frame(height: 1)
            .padding(.leading, 54)
    }
}
