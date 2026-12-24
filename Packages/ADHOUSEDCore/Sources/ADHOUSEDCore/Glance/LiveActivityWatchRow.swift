#if os(iOS)
import AppIntents
import SwiftUI

/// A chore on a watch, next to a circle that marks it done.
struct LiveActivityWatchRow: View {
    let choreID: UUID
    let choreTitle: String
    let color: Color
    let words: ActivityWords

    var body: some View {
        HStack(spacing: 4) {
            Button(intent: CompleteTaskIntent(taskIDString: choreID.uuidString, fromWidgetUndoable: true)) {
                WatchCircle(isDone: false, color: color)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Mark \(choreTitle) done")
            LiveActivitySmallHeadline(words: words)
        }
        .padding(.leading, -WatchCircle.overhang)
    }
}

/// The chore that was just done, for as long as a tap can take that back.
struct LiveActivityWatchUndoRow: View {
    let choreID: UUID
    let choreTitle: String

    var body: some View {
        Button(intent: UndoCompleteTaskIntent(taskIDString: choreID.uuidString)) {
            HStack(spacing: 4) {
                WatchCircle(isDone: true, color: nil)
                LiveActivitySmallHeadline(words: ActivityWords(choreTitle, facts: ["Tap to undo"]), needsFacts: true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Undo \(choreTitle)")
        .padding(.leading, -WatchCircle.overhang)
    }
}

/// A circle that can be tapped well beyond its edge. On the left the target may cover the margin. That way the circle
/// lines up with the marks of the other layouts, and the words keep their room.
private struct WatchCircle: View {
    static let overhang = (target - size) / 2
    private static let size: CGFloat = 30
    private static let target: CGFloat = 44

    let isDone: Bool
    let color: Color?

    var body: some View {
        CheckCircle(isDone: isDone, color: color, size: Self.size)
            .frame(width: Self.target, height: Self.target)
    }
}
#endif
