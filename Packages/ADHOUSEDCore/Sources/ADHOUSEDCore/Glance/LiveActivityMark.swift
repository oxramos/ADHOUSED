#if os(iOS)
import SwiftUI
import WidgetKit

/// The round mark at the start of a Live Activity: a chore in its freshness ring, or a symbol while no chore is up.
struct LiveActivityMark: View {
    enum Kind: Equatable {
        case chore(TodayActivityState.Chore)
        case allDone
        case paused
        case dayOver
        case alarm
    }

    @Environment(\.liveActivitySetting) private var setting
    let kind: Kind
    let size: CGFloat

    var body: some View {
        Group {
            switch kind {
            case .chore(let chore):
                FreshnessDial(
                    iconSymbol: setting.icon(chore.iconSymbol, orElse: chore.room.symbolName),
                    fill: chore.fill,
                    stage: chore.stage,
                    size: size
                )
            case .allDone:
                FreshnessDial(iconSymbol: "checkmark", fill: 1, stage: .fresh, size: size)
            case .paused:
                QuietMark(symbol: "pause.fill", size: size)
            case .dayOver:
                QuietMark(symbol: "moon.fill", size: size)
            case .alarm:
                QuietMark(symbol: "alarm.fill", size: size)
            }
        }
        .widgetAccentable()
    }
}

private struct QuietMark: View {
    @Environment(\.adhousedTheme) private var theme
    let symbol: String
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle().fill(theme.secondaryInk.opacity(0.1))
            Circle().strokeBorder(theme.secondaryInk.opacity(0.5), lineWidth: max(2, size * 0.065))
            Image(systemName: symbol)
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(theme.secondaryInk)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

extension LiveActivitySetting {
    /// An emoji without its colors is only a blob, so a symbol steps in for it.
    func icon(_ icon: String, orElse symbol: String) -> String {
        !hasColor && icon.hasPrefix("emoji:") ? symbol : icon
    }
}
#endif
