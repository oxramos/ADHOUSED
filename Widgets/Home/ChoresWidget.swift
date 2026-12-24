import ADHOUSEDCore
import SwiftUI
import WidgetKit

/// What's up next, with a check to tap as soon as it's done.
struct ChoresWidget: Widget {
    /// Saved with every widget on people's Home Screens. A different name would make those disappear.
    static let kind = "ADHOUSEDFocusWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: Self.kind,
            intent: ADHOUSEDWidgetConfigIntent.self,
            provider: ChoresProvider()
        ) { entry in
            WidgetChrome(entry: entry) { WidgetChoresView(entry.content, layout: $0) }
        }
        .configurationDisplayName("Chores")
        .description("See what's next and check it off.")
        .supportedFamilies(families)
    }

    private var families: [WidgetFamily] {
        var families: [WidgetFamily] = [
            .systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryCircular, .accessoryInline
        ]
        if #available(iOS 27, *) { families.append(.systemExtraLargePortrait) }
        return families
    }
}

private struct ChoresProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> WidgetEntry<WidgetChoresContent> {
        .sample(.sample, isPlaceholder: true)
    }

    func snapshot(
        for configuration: ADHOUSEDWidgetConfigIntent,
        in context: Context
    ) async -> WidgetEntry<WidgetChoresContent> {
        if context.isPreview { return .sample(.sample) }
        let plan = await WidgetTimelines.chores(showing: WidgetSelection(configuration))
        return WidgetEntry(plan.current, look: plan.look, until: plan.refreshAt)
    }

    func timeline(
        for configuration: ADHOUSEDWidgetConfigIntent,
        in context: Context
    ) async -> Timeline<WidgetEntry<WidgetChoresContent>> {
        Timeline(await WidgetTimelines.chores(showing: WidgetSelection(configuration)))
    }
}
