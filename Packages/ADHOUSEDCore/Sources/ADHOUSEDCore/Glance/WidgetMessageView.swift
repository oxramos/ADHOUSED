import SwiftUI
import WidgetKit

/// A widget without anything to check off: the day is done, there's a break, or there are no chores yet.
struct WidgetMessageView: View {
    @Environment(\.adhousedTheme) private var theme
    let message: WidgetMessage
    let layout: WidgetLayout

    var body: some View {
        if layout == .small {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    WidgetMessageBadge(message: message, size: 40)
                    if let heading = message.heading {
                        caption(heading)
                            .lineLimit(1)
                            .minimumScaleFactor(0.88)
                    }
                }
                text(heading: nil, detail: message.detail, detailLines: 3)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            }
        } else if let more = message.more {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) {
                    WidgetMessageBadge(message: message, size: 44)
                    text(heading: message.heading, detail: more.kind.heading, detailLines: 1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                WidgetHairline()
                    .padding(.top, layout == .medium ? 5 : 10)
                    .padding(.bottom, 3)
                WidgetRows(due: [], more: more, style: layout == .medium ? .compact : .regular, showsHeading: false)
            }
        } else if layout == .medium {
            HStack(spacing: 14) {
                WidgetMessageBadge(message: message, size: 52)
                text(heading: message.heading, detail: message.detail, detailLines: 4)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } else {
            VStack(spacing: 14) {
                WidgetMessageBadge(message: message, size: 72)
                text(heading: message.heading, detail: message.detail, detailLines: 4, alignment: .center)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func text(
        heading: String?,
        detail: String?,
        detailLines: Int,
        alignment: HorizontalAlignment = .leading
    ) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            if let heading {
                caption(heading)
            }
            Text(message.title)
                .themeFont(.cardTitle, in: theme)
                .foregroundStyle(theme.primaryInk)
                .lineLimit(2)
            if let detail {
                caption(detail)
                    .lineLimit(detailLines)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .themeFont(.caption, in: theme)
            .foregroundStyle(theme.secondaryInk)
    }
}

/// The picture that goes with a message. A finished day gets its full ring.
struct WidgetMessageBadge: View {
    @Environment(\.adhousedTheme) private var theme
    let message: WidgetMessage
    let size: CGFloat

    var body: some View {
        if message.isDayDone {
            WidgetDayRing(progress: 1, size: size)
        } else {
            ChoreGlyph(iconSymbol: message.symbol, color: theme.accentInk, size: size * 0.46)
                .frame(width: size, height: size)
                .background(theme.accentPrimary.opacity(theme.isDark ? 0.16 : 0.1), in: Circle())
                .widgetAccentable()
                .accessibilityHidden(true)
        }
    }
}
