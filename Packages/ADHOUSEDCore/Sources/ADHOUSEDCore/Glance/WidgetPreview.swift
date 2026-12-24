#if os(iOS)
import SwiftUI

/// The app's widgets drawn with sample chores, for showing people what to expect in Settings.
///
/// These are the real widget views at the size they have on an iPhone with a 6.1-inch screen, so the medium one needs
/// 338 points of width.
public struct WidgetPreview: View {
    public enum Kind: CaseIterable, Sendable {
        case choresSmall
        case choresMedium
        case homeSmall
        case lockScreenCircular
        case lockScreenRectangular
    }

    private let kind: Kind

    public init(_ kind: Kind) {
        self.kind = kind
    }

    public var body: some View {
        Group {
            if kind.isOnLockScreen {
                LockScreenPreview(kind: kind)
            } else {
                HomeScreenPreview(kind: kind)
            }
        }
        // Someone's text size applies to their real widgets. Here it would only push the samples out of their frames.
        .dynamicTypeSize(.large)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(kind.description)
        .accessibilityAddTraits(.isImage)
    }
}

private extension WidgetPreview.Kind {
    var isOnLockScreen: Bool { self == .lockScreenCircular || self == .lockScreenRectangular }

    var layout: WidgetLayout {
        switch self {
        case .choresSmall, .homeSmall: .small
        case .choresMedium: .medium
        case .lockScreenCircular: .circular
        case .lockScreenRectangular: .rectangular
        }
    }

    var size: CGSize {
        switch layout {
        case .medium: CGSize(width: 338, height: 158)
        case .circular: CGSize(width: 72, height: 72)
        case .rectangular: CGSize(width: 160, height: 72)
        default: CGSize(width: 158, height: 158)
        }
    }

    var description: String {
        switch self {
        case .choresSmall: "Small widget with the next chore and a button to mark it done"
        case .choresMedium: "Medium widget with the next three chores and buttons to mark them done"
        case .homeSmall: "Small widget with a ring for every room that shows how fresh it is"
        case .lockScreenCircular: "Round Lock Screen widget that says 3 chores are left"
        case .lockScreenRectangular: "Wide Lock Screen widget with the next two chores"
        }
    }

    @MainActor @ViewBuilder var widget: some View {
        if self == .homeSmall {
            WidgetHomeView(.sample, layout: layout)
        } else {
            WidgetChoresView(.sample, layout: layout)
        }
    }
}

/// A widget on its card, in the theme of the screen around it.
private struct HomeScreenPreview: View {
    let kind: WidgetPreview.Kind

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        kind.widget
            .padding(16)
            .frame(width: kind.size.width, height: kind.size.height)
            .background { WidgetBackground() }
            .containerShape(shape)
            .clipShape(shape)
            .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
    }
}

/// A widget the way the Lock Screen shows it: white, over a dark wallpaper.
private struct LockScreenPreview: View {
    @Environment(\.adhousedTheme) private var theme
    let kind: WidgetPreview.Kind

    var body: some View {
        kind.widget
            .frame(width: kind.size.width, height: kind.size.height)
            .background {
                if kind.layout == .circular {
                    Circle().fill(.white.opacity(0.14))
                }
            }
            .environment(\.widgetSurface, .vibrant)
            .environment(\.adhousedTheme, theme.vibrant)
            .padding(14)
            .background(
                LinearGradient(
                    colors: [Color(white: 0.3), Color(white: 0.18)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 20, style: .continuous)
            )
    }
}
#endif
