import ADHOUSEDCore
import SwiftUI
import WidgetKit

/// What a widget shows from one moment on.
struct WidgetEntry<Content: Equatable & Sendable>: TimelineEntry {
    let date: Date
    let content: Content
    let look: WidgetLook
    var relevance: TimelineEntryRelevance?
    /// Only stands in until the widget has read the home, so its texts are blanked out.
    var isPlaceholder = false
}

extension WidgetEntry {
    /// Made-up content, for the gallery and for placeholders.
    static func sample(_ content: Content, isPlaceholder: Bool = false) -> WidgetEntry {
        WidgetEntry(date: .now, content: content, look: .current, isPlaceholder: isPlaceholder)
    }

    /// - Parameter end: When the next moment replaces this one, or when the widget reads the home again.
    init(_ moment: WidgetPlan<Content>.Moment, look: WidgetLook, until end: Date) {
        self.init(
            date: moment.date,
            content: moment.content,
            look: look,
            relevance: TimelineEntryRelevance(
                score: Float(moment.relevance),
                duration: max(0, end.timeIntervalSince(moment.date))
            )
        )
    }
}

extension Timeline {
    init<Content>(_ plan: WidgetPlan<Content>) where EntryType == WidgetEntry<Content> {
        let ends = plan.moments.dropFirst().map(\.date) + [plan.refreshAt]
        self.init(
            entries: zip(plan.moments, ends).map { WidgetEntry($0, look: plan.look, until: $1) },
            policy: .after(plan.refreshAt)
        )
    }
}
