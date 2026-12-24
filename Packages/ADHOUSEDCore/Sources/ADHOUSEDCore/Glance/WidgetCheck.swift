import AppIntents
import SwiftUI
import WidgetKit

/// The "done" control of a widget. Nothing else on it completes a chore.
struct WidgetCheck: View {
    let chore: WidgetChore
    var size: CGFloat = 26
    var targetHeight = Self.targetSize

    static let targetSize: CGFloat = 44

    var body: some View {
        toggle
            .toggleStyle(WidgetCheckStyle(size: size, targetHeight: targetHeight))
            // The target reaches past the circle without taking up any room.
            .padding(.horizontal, (size - Self.targetSize) / 2)
            .padding(.vertical, (size - targetHeight) / 2)
            .accessibilityLabel(chore.isDone ? "\(chore.title), done" : "Mark \(chore.title) done")
    }

    /// A toggle and not a button, because it shows its new state right away while the widget is still being redrawn.
    @ViewBuilder private var toggle: some View {
        if chore.isDone {
            Toggle(isOn: true, intent: UndoCompleteTaskIntent(taskIDString: chore.id.uuidString)) { EmptyView() }
        } else {
            Toggle(isOn: false, intent: CompleteTaskIntent(taskIDString: chore.id.uuidString)) { EmptyView() }
        }
    }
}

private struct WidgetCheckStyle: ToggleStyle {
    let size: CGFloat
    let targetHeight: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        WidgetCheckMark(isDone: configuration.isOn, size: size)
            .frame(width: WidgetCheck.targetSize, height: targetHeight)
            .contentShape(Rectangle())
    }
}

/// The circle itself.
struct WidgetCheckMark: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.widgetSurface) private var surface
    let isDone: Bool
    let size: CGFloat

    var body: some View {
        Group {
            if isDone, surface.isMonochrome {
                // Without colors a mark on a filled circle disappears, so it has to be cut out.
                Image(systemName: isSquared ? "checkmark.square.fill" : "checkmark.circle.fill")
                    .resizable()
                    .foregroundStyle(theme.primaryInk)
                    .frame(width: size, height: size)
            } else {
                CheckCircle(isDone: isDone, size: size)
            }
        }
        .widgetAccentable()
    }

    private var isSquared: Bool { theme.isTerminalHUD || theme.usesHardOffsetShadow }
}
