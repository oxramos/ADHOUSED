import ADHOUSEDCore
import SwiftUI

private struct UndoToastModifier: ViewModifier {
    @Environment(AppSession.self) private var session

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            if let offer = session.undoOffer {
                UndoToast(offer: offer)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }
}

extension View {
    /// Shows the latest undo offer just above the tab bar.
    func undoToast() -> some View {
        modifier(UndoToastModifier())
    }
}

private struct UndoToast: View {
    let offer: UndoOffer
    @Environment(AppSession.self) private var session
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: offer.systemImage)
                .foregroundStyle(theme.freshInk)
                .symbolEffect(.bounce, value: offer.id)
                .accessibilityHidden(true)
            Text(offer.message)
                .themeFont(.subheadlineStrong, in: theme)
                .foregroundStyle(theme.primaryInk)
                .lineLimit(2)
            Spacer(minLength: 4)
            Button("Undo", action: session.takeUndo)
                .buttonStyle(.ad(.quiet, size: .small))
        }
        .padding(.leading, 18)
        .padding(.trailing, 8)
        .padding(.vertical, 4)
        .glassEffect(.regular.interactive(), in: .capsule)
        .gesture(
            DragGesture(minimumDistance: 12).onEnded { drag in
                if drag.translation.height > 10 { session.dismissUndo() }
            }
        )
        .accessibilityElement(children: .contain)
        .onAppear { AccessibilityNotification.Announcement("\(offer.message). Undo available.").post() }
    }
}
