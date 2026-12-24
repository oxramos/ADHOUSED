#if os(iOS)
import SwiftUI

/// A Live Activity with something to say and at most one thing to do. It takes up less of the screen than a chore.
struct LiveActivityMessage<Mark: View, Action: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let words: ActivityWords
    @ViewBuilder let mark: Mark
    @ViewBuilder let action: Action

    var body: some View {
        // With large text the end of a long name goes before the facts, which say why there is nothing to do.
        ViewThatFits(in: .vertical) {
            row(titleLines: 2, factLines: 2)
            row(titleLines: 2, factLines: 1)
            row(titleLines: 1, factLines: 1)
        }
    }

    private func row(titleLines: Int, factLines: Int) -> some View {
        HStack(spacing: 12) {
            if !dynamicTypeSize.isAccessibilitySize { mark }
            LiveActivityHeadline(words: words, titleLines: titleLines, factLines: factLines)
                .frame(maxWidth: .infinity, alignment: .leading)
            action
        }
    }
}
#endif
