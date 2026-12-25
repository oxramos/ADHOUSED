import SwiftUI
import WidgetKit

/// The chores widget at any size.
public struct WidgetChoresView: View {
    private let content: WidgetChoresContent
    private let layout: WidgetLayout

    public init(_ content: WidgetChoresContent, layout: WidgetLayout) {
        self.content = content
        self.layout = layout
    }

    public var body: some View {
        Group {
            switch layout {
            case .small: small
            case .medium, .large, .extraLarge: larger
            case .rectangular: WidgetRectangularView(content: content)
            case .circular: WidgetCircularView(content: content)
            case .inline: WidgetInlineView(content: content)
            }
        }
        .dynamicTypeSize(...layout.largestTextSize)
        .widgetURL(content.route(showsOneChore: layout.showsOneChore).url)
    }

    @ViewBuilder private var small: some View {
        switch content.state {
        case .chores(let list):
            if let upNext = list.chores.first {
                WidgetSmallView(chore: upNext, remindersReturn: list.remindersReturn)
            }
        case .oneChore(let chore):
            WidgetSmallView(chore: chore, showsLastDone: true)
        case .message(let message):
            WidgetMessageView(message: message, layout: layout)
        }
    }

    @ViewBuilder private var larger: some View {
        switch content.state {
        case .chores(let list):
            if list.chores.count == 1, list.more == nil, let only = list.chores.first {
                WidgetOneChoreView(chore: only, remindersReturn: list.remindersReturn, isLarge: layout != .medium)
            } else if layout == .medium {
                WidgetMediumView(list: list)
            } else {
                WidgetLargeView(list: list)
            }
        case .oneChore(let chore):
            WidgetOneChoreView(chore: chore, isLarge: layout != .medium)
        case .message(let message):
            WidgetMessageView(message: message, layout: layout)
        }
    }
}
