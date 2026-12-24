import Foundation

/// What a widget shows over the coming hours, worked out in one go because the system may not ask again for a while.
public struct WidgetPlan<Content: Equatable & Sendable>: Sendable {
    public struct Moment: Sendable {
        public let date: Date
        public let content: Content
        /// How useful the widget is from here on, compared with its other moments. Zero when there's nothing to do.
        public let relevance: Double
    }

    /// In order. The first one starts right away.
    public let moments: [Moment]
    /// When to read the home again. Any change made in the app asks for a new plan sooner.
    public let refreshAt: Date
    public let look: WidgetLook

    public var current: Moment { moments[0] }
}
