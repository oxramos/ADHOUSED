import SwiftUI

/// Title block at the top of a screen. Omarchy themes keep their block lettering.
public struct ScreenHeader<Trailing: View>: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let title: String
    private let subtitle: String?
    private let trailing: Trailing

    public init(_ title: String, subtitle: String? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    public var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 16))
        layout {
            VStack(alignment: .leading, spacing: 4) {
                HeroTitle(title)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .themeFont(.body, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

public extension ScreenHeader where Trailing == EmptyView {
    init(_ title: String, subtitle: String? = nil) {
        self.init(title, subtitle: subtitle) { EmptyView() }
    }
}

/// Screen-title lettering: chiseled Omarchy blocks in terminal themes, plain heavy type elsewhere.
public struct HeroTitle: View {
    @Environment(\.adhousedTheme) private var theme
    private let title: String

    public init(_ title: String) {
        self.title = title
    }

    public var body: some View {
        if theme.usesOmarchyBlockLettering {
            let lettering = Text(ADHOUSEDFontRegistry.sanitizeForOmarchyDisplay(title))
            lettering
                .themeFont(.heroDisplay, in: theme)
                .lineSpacing(4)
                .foregroundStyle(theme.heroLetteringGradient)
                .background(alignment: .topLeading) {
                    lettering
                        .themeFont(.heroDisplay, in: theme)
                        .lineSpacing(4)
                        .foregroundStyle(.black.opacity(theme.isDark ? 0.6 : 0.15))
                        .offset(x: 1.5, y: 2)
                        .accessibilityHidden(true)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(title)
        } else {
            Text(title)
                .themeFont(.heroDisplay, in: theme)
                .foregroundStyle(theme.primaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Heading above a group of rows, with an optional count and a trailing control.
public struct SectionHeading<Trailing: View>: View {
    @Environment(\.adhousedTheme) private var theme
    private let title: String
    private let count: Int?
    private let trailing: Trailing

    public init(_ title: String, count: Int? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.count = count
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if theme.isTerminalHUD {
                Text("▸")
                    .themeFont(.sectionTitle, in: theme)
                    .foregroundStyle(theme.focusGradient)
                    .accessibilityHidden(true)
            }
            Text(title)
                .themeFont(.sectionTitle, in: theme)
                .foregroundStyle(theme.primaryInk)
            if let count {
                Text("\(count)")
                    .themeFont(.captionStrong, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                    .monospacedDigit()
            }
            Spacer(minLength: 8)
            trailing
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isHeader)
    }
}

public extension SectionHeading where Trailing == EmptyView {
    init(_ title: String, count: Int? = nil) {
        self.init(title, count: count) { EmptyView() }
    }
}

/// What a list shows when it has nothing in it: what that means and, if useful, one next step.
public struct EmptyStateView<Actions: View>: View {
    @Environment(\.adhousedTheme) private var theme
    private let systemImage: String
    private let title: String
    private let message: String
    private let actions: Actions

    public init(systemImage: String, title: String, message: String, @ViewBuilder actions: () -> Actions) {
        self.systemImage = systemImage
        self.title = title
        self.message = message
        self.actions = actions()
    }

    public var body: some View {
        VStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 40, weight: .medium))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(theme.accentInk)
                .accessibilityHidden(true)
            VStack(spacing: 6) {
                Text(title)
                    .themeFont(.sectionTitle, in: theme)
                    .foregroundStyle(theme.primaryInk)
                Text(message)
                    .themeFont(.body, in: theme)
                    .foregroundStyle(theme.secondaryInk)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            actions
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 20)
    }
}

public extension EmptyStateView where Actions == EmptyView {
    init(systemImage: String, title: String, message: String) {
        self.init(systemImage: systemImage, title: title, message: message) { EmptyView() }
    }
}

/// One message with up to two actions, shown above a screen's content.
public struct NoticeCard<Actions: View>: View {
    @Environment(\.adhousedTheme) private var theme
    private let systemImage: String
    private let title: String
    private let message: String?
    private let tint: Color?
    private let onDismiss: (() -> Void)?
    private let actions: Actions

    public init(
        systemImage: String,
        title: String,
        message: String? = nil,
        tint: Color? = nil,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder actions: () -> Actions
    ) {
        self.systemImage = systemImage
        self.title = title
        self.message = message
        self.tint = tint
        self.onDismiss = onDismiss
        self.actions = actions()
    }

    public var body: some View {
        let color = tint ?? theme.accentPrimary
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: systemImage)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: 26)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .themeFont(.cardTitle, in: theme)
                        .foregroundStyle(theme.primaryInk)
                    if let message {
                        Text(message)
                            .themeFont(.caption, in: theme)
                            .foregroundStyle(theme.secondaryInk)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if let onDismiss {
                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(theme.secondaryInk)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, -12)
                    .padding(.trailing, -12)
                    .accessibilityLabel("Dismiss")
                }
            }
            if Actions.self != EmptyView.self {
                HStack(spacing: 8) { actions }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .adCard(.tinted(color))
    }
}

public extension NoticeCard where Actions == EmptyView {
    init(
        systemImage: String,
        title: String,
        message: String? = nil,
        tint: Color? = nil,
        onDismiss: (() -> Void)? = nil
    ) {
        self.init(systemImage: systemImage, title: title, message: message, tint: tint, onDismiss: onDismiss) { EmptyView() }
    }
}
