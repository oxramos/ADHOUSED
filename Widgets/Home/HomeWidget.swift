import ADHOUSEDCore
import SwiftUI
import WidgetKit

/// How fresh every room is, as a ring per room.
struct HomeWidget: Widget {
    /// Saved with every widget on people's Home Screens. A different name would make those disappear.
    static let kind = "ADHOUSEDHomeWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: HomeProvider()) { entry in
            WidgetChrome(entry: entry) { WidgetHomeView(entry.content, layout: $0) }
        }
        .configurationDisplayName("Home")
        .description("See how fresh every room is.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular])
    }
}

private struct HomeProvider: TimelineProvider {
    func placeholder(in context: Context) -> WidgetEntry<WidgetHomeContent> {
        .sample(.sample, isPlaceholder: true)
    }

    func getSnapshot(
        in context: Context,
        completion: @escaping @Sendable (WidgetEntry<WidgetHomeContent>) -> Void
    ) {
        if context.isPreview {
            completion(.sample(.sample))
            return
        }
        Task {
            let plan = await WidgetTimelines.rooms()
            completion(WidgetEntry(plan.current, look: plan.look, until: plan.refreshAt))
        }
    }

    func getTimeline(
        in context: Context,
        completion: @escaping @Sendable (Timeline<WidgetEntry<WidgetHomeContent>>) -> Void
    ) {
        Task {
            completion(Timeline(await WidgetTimelines.rooms()))
        }
    }
}
