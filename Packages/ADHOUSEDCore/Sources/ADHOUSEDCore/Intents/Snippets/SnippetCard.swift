#if os(iOS)
import SwiftUI

/// What Siri's answers are drawn on: a card in the person's own theme.
struct SnippetCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let look: WidgetLook
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background { WidgetBackground() }
        .environment(\.adhousedTheme, look.theme(on: .themed, systemScheme: colorScheme))
    }
}
#endif
