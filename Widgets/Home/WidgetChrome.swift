import ADHOUSEDCore
import SwiftUI
import WidgetKit

/// Finds out where a widget is drawn, and gives its content the theme, the card and the shape that go with that place.
struct WidgetChrome<EntryContent: Equatable & Sendable, Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.showsWidgetContainerBackground) private var showsCard
    let entry: WidgetEntry<EntryContent>
    @ViewBuilder let content: (WidgetLayout) -> Content

    var body: some View {
        let theme = entry.look.theme(on: surface, systemScheme: colorScheme)
        placed
            .redacted(reason: entry.isPlaceholder ? .placeholder : [])
            .environment(\.widgetSurface, surface)
            .environment(\.adhousedTheme, theme)
            .containerBackground(for: .widget) {
                WidgetBackground().environment(\.adhousedTheme, theme)
            }
    }

    @ViewBuilder
    private var placed: some View {
        if family == .accessoryCircular {
            ZStack {
                AccessoryWidgetBackground()
                content(layout)
            }
        } else {
            content(layout)
        }
    }

    private var surface: WidgetSurface {
        switch renderingMode {
        case .vibrant: .vibrant
        case .accented: .tinted
        default: showsCard ? .themed : .distant
        }
    }

    private var layout: WidgetLayout {
        if #available(iOS 27, *), family == .systemExtraLargePortrait { return .extraLarge }
        return switch family {
        case .systemMedium: .medium
        case .systemLarge: .large
        case .accessoryRectangular: .rectangular
        case .accessoryCircular: .circular
        case .accessoryInline: .inline
        default: .small
        }
    }
}
