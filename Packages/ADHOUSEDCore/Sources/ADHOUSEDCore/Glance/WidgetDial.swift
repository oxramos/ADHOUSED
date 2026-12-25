import SwiftUI
import WidgetKit

/// A chore's icon in its freshness ring.
struct WidgetDial: View {
    @Environment(\.widgetSurface) private var surface
    let chore: WidgetChore
    let size: CGFloat

    var body: some View {
        FreshnessDial(iconSymbol: chore.icon(on: surface), fill: chore.freshness, stage: chore.stage, size: size)
            .widgetAccentable()
    }
}

extension WidgetChore {
    /// An emoji without its colors is only a blob, so the room's symbol steps in for it.
    func icon(on surface: WidgetSurface) -> String {
        surface.isMonochrome && iconSymbol.hasPrefix("emoji:") ? room.symbolName : iconSymbol
    }
}
