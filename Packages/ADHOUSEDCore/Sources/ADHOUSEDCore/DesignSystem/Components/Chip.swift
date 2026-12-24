import SwiftUI

/// A small rounded label. Wrap it in a `Button` or `Menu` with `.buttonStyle(.plain)` to make it interactive:
/// it already reserves a 44 point tall target.
public struct Chip: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize
    private let title: String
    private let systemImage: String?
    private let isSelected: Bool
    private let tint: Color?
    private let showsMenuIndicator: Bool

    public init(
        _ title: String,
        systemImage: String? = nil,
        isSelected: Bool = false,
        tint: Color? = nil,
        showsMenuIndicator: Bool = false
    ) {
        self.title = title
        self.systemImage = systemImage
        self.isSelected = isSelected
        self.tint = tint
        self.showsMenuIndicator = showsMenuIndicator
    }

    public var body: some View {
        let fill = tint ?? theme.accentPrimary
        let shape = theme.controlShape
        HStack(spacing: 6) {
            if let systemImage {
                Image(systemName: systemImage)
                    .imageScale(.small)
                    .foregroundStyle(isSelected ? Color.idealForeground(on: fill) : tint ?? theme.accentInk)
            }
            Text(title)
                .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
            if showsMenuIndicator {
                Image(systemName: "chevron.up.chevron.down")
                    .imageScale(.small)
                    .opacity(0.55)
            }
        }
        .themeFont(.pillLabel, in: theme)
        .foregroundStyle(isSelected ? Color.idealForeground(on: fill) : theme.primaryInk)
        .padding(.horizontal, 13)
        .padding(.vertical, 6)
        .frame(minHeight: 36)
        .background {
            shape.fill(isSelected ? fill : theme.cardSurface)
            shape.strokeBorder(isSelected ? .clear : theme.hairline, lineWidth: theme.usesHardOffsetShadow ? 1.5 : 1)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A non-interactive status word such as "Due today", colored and paired with a symbol so it never relies on color alone.
public struct StatusLabel: View {
    @Environment(\.adhousedTheme) private var theme
    private let title: String
    private let systemImage: String?
    private let color: Color?

    public init(_ title: String, systemImage: String? = nil, color: Color? = nil) {
        self.title = title
        self.systemImage = systemImage
        self.color = color
    }

    public var body: some View {
        HStack(spacing: 4) {
            if let systemImage {
                Image(systemName: systemImage).imageScale(.small)
            }
            Text(title)
        }
        .themeFont(.captionStrong, in: theme)
        .foregroundStyle(color ?? theme.secondaryInk)
        .accessibilityElement(children: .combine)
    }
}

/// Facts about a chore separated by dots, wrapping onto more lines at large text sizes.
public struct MetaLine: View {
    @Environment(\.adhousedTheme) private var theme
    private let facts: [String]
    private let style: ThemeTextStyle

    public init(_ facts: [String?], style: ThemeTextStyle = .caption) {
        self.facts = facts.compactMap { $0 }.filter { !$0.isEmpty }
        self.style = style
    }

    public var body: some View {
        Text(facts.joined(separator: " · "))
            .themeFont(style, in: theme)
            .foregroundStyle(theme.secondaryInk)
            .accessibilityLabel(facts.joined(separator: ", "))
    }
}
