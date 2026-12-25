import SwiftUI

/// The chore a widget is about, larger than everything else on it.
struct WidgetHero: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let chore: WidgetChore
    /// Off where a heading already says when the chore is due.
    var showsDue = true
    /// For a large widget with nothing else on it.
    var isExtraLarge = false

    var body: some View {
        HStack(spacing: 12) {
            if chore.progress == .justDone {
                HStack(spacing: 12) {
                    dial
                    WidgetJustDoneText(chore: chore, titleStyle: titleStyle, lineLimit: lineLimit)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Link(destination: AppRoute.chore(chore.id).url) {
                    HStack(spacing: 12) {
                        dial
                        VStack(alignment: .leading, spacing: 2) {
                            WidgetChoreTitle(chore: chore, style: titleStyle, lineLimit: lineLimit)
                            WidgetFacts(chore: chore, showsDue: showsDue || chore.isDone)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("\(chore.title), \(chore.spokenFacts)")
            }
            WidgetCheck(chore: chore, size: isExtraLarge ? 44 : 36)
        }
        // The rows below take what's left, and not the other way around.
        .fixedSize(horizontal: false, vertical: true)
    }

    private var titleStyle: ThemeTextStyle { isExtraLarge ? .title : .cardTitle }
    private var lineLimit: Int { isExtraLarge ? 3 : 2 }

    @ViewBuilder private var dial: some View {
        if !dynamicTypeSize.isAccessibilitySize {
            WidgetDial(chore: chore, size: isExtraLarge ? 60 : 44)
        }
    }
}
