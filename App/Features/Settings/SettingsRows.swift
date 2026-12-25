import ADHOUSEDCore
import SwiftUI

/// What a row starts with.
enum SettingsRowIcon {
    case symbol(String)
    case person(HouseholdMember)
}

/// What every settings row has in common: an optional icon, what it's about, what it's set to, and room for a
/// control at the end. The value drops below the title when the two don't fit side by side.
struct SettingsRowLayout<Accessory: View>: View {
    private let title: String
    private let value: String?
    private let detail: String?
    private let icon: SettingsRowIcon?
    private let titleColor: Color?
    private let accessory: Accessory
    @Environment(\.adhousedTheme) private var theme

    init(
        _ title: String,
        value: String? = nil,
        detail: String? = nil,
        icon: SettingsRowIcon? = nil,
        titleColor: Color? = nil,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.title = title
        self.value = value
        self.detail = detail
        self.icon = icon
        self.titleColor = titleColor
        self.accessory = accessory()
    }

    var body: some View {
        RowOrColumn {
            iconView
            HStack(spacing: 10) {
                text
                accessory
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var iconView: some View {
        switch icon {
        case .symbol(let name):
            ChoreIconBadgeView(iconSymbol: name, tint: titleColor ?? theme.accentInk, size: 34)
        case .person(let person):
            MemberAvatar(member: person)
                // The row already says their name.
                .accessibilityHidden(true)
        case nil:
            EmptyView()
        }
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: 3) {
            if let value {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        titleText
                        Spacer(minLength: 0)
                        valueText(value)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        titleText
                        valueText(value)
                    }
                }
            } else {
                titleText
            }
            if let detail {
                Text(detail)
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.secondaryInk)
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var titleText: some View {
        Text(title)
            .themeFont(.bodyStrong, in: theme)
            .foregroundStyle(titleColor ?? theme.primaryInk)
    }

    private func valueText(_ value: String) -> some View {
        Text(value)
            .themeFont(.body, in: theme)
            .foregroundStyle(theme.secondaryInk)
    }
}

extension SettingsRowLayout where Accessory == EmptyView {
    init(
        _ title: String,
        value: String? = nil,
        detail: String? = nil,
        icon: SettingsRowIcon? = nil,
        titleColor: Color? = nil
    ) {
        self.init(title, value: value, detail: detail, icon: icon, titleColor: titleColor) { EmptyView() }
    }
}

/// Text with a control of its own at the end, or below it at accessibility text sizes.
///
/// VoiceOver only finds the control, so give that a label that says what the text says.
struct SettingsControlRow<Control: View>: View {
    private let title: String
    private let detail: String?
    private let control: Control
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(_ title: String, detail: String? = nil, @ViewBuilder control: () -> Control) {
        self.title = title
        self.detail = detail
        self.control = control()
    }

    var body: some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        RowOrColumn(spacing: 0, columnSpacing: 0) {
            SettingsRowLayout(title, detail: detail)
                .accessibilityHidden(true)
            HStack(spacing: 8) { control }
                .padding(isLarge ? [.horizontal, .bottom] : .trailing, 16)
        }
    }
}

/// Something that's on or off.
struct SettingsToggleRow: View {
    private let title: String
    private let detail: String?
    @Binding private var isOn: Bool
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(_ title: String, detail: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.detail = detail
        _isOn = isOn
    }

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                SettingsControlRow(title, detail: detail) { toggle.labelsHidden() }
            } else {
                toggle.padding(.trailing, 16)
            }
        }
        .tint(theme.accentPrimary)
    }

    private var toggle: some View {
        Toggle(isOn: $isOn) { SettingsRowLayout(title, detail: detail) }
    }
}

/// One choice out of a few. The whole row opens the menu.
struct SettingsPickerRow<Value: Hashable>: View {
    private let title: String
    private let detail: String?
    @Binding private var selection: Value
    private let options: [Value]
    private let name: (Value) -> String
    @Environment(\.adhousedTheme) private var theme

    init(
        _ title: String,
        detail: String? = nil,
        selection: Binding<Value>,
        options: [Value],
        name: @escaping (Value) -> String
    ) {
        self.title = title
        self.detail = detail
        _selection = selection
        self.options = options
        self.name = name
    }

    var body: some View {
        Menu {
            Picker(title, selection: $selection) {
                ForEach(options, id: \.self) { option in
                    Text(name(option)).tag(option)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            SettingsRowLayout(title, value: name(selection), detail: detail) {
                Image(systemName: "chevron.up.chevron.down")
                    .imageScale(.small)
                    .foregroundStyle(theme.accentInk)
                    .accessibilityHidden(true)
            }
        }
        .menuStyle(.button)
        .buttonStyle(.pressableRow)
    }
}

/// Opens another settings page.
struct SettingsLinkRow: View {
    private let title: String
    private let value: String?
    private let detail: String?
    private let icon: SettingsRowIcon?
    private let needsAttention: Bool
    private let destination: SettingsDestination
    @Environment(\.adhousedTheme) private var theme

    /// - Parameter needsAttention: Marks a page where something has to be fixed. `detail` should say what.
    init(
        _ title: String,
        value: String? = nil,
        detail: String? = nil,
        icon: SettingsRowIcon? = nil,
        needsAttention: Bool = false,
        to destination: SettingsDestination
    ) {
        self.title = title
        self.value = value
        self.detail = detail
        self.icon = icon
        self.needsAttention = needsAttention
        self.destination = destination
    }

    var body: some View {
        NavigationLink(value: destination) {
            SettingsRowLayout(title, value: value, detail: detail, icon: icon) {
                if needsAttention {
                    Image(systemName: "exclamationmark.circle.fill")
                        .foregroundStyle(theme.accentInk)
                        .accessibilityHidden(true)
                }
                Image(systemName: "chevron.forward")
                    .imageScale(.small)
                    .foregroundStyle(theme.secondaryInk)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(.pressableRow)
    }
}

/// Does something right away or opens another sheet.
struct SettingsButtonRow: View {
    private let title: String
    private let detail: String?
    private let systemImage: String
    private let action: () -> Void
    @Environment(\.adhousedTheme) private var theme

    init(_ title: String, detail: String? = nil, systemImage: String, action: @escaping () -> Void) {
        self.title = title
        self.detail = detail
        self.systemImage = systemImage
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            SettingsRowLayout(title, detail: detail, icon: .symbol(systemImage), titleColor: theme.accentInk)
        }
        .buttonStyle(.pressableRow)
    }
}

/// A time of day, in minutes after midnight.
struct SettingsTimeRow: View {
    private let title: String
    @Binding private var minutes: Int
    private let range: ClosedRange<Int>

    init(_ title: String, minutes: Binding<Int>, in range: ClosedRange<Int>) {
        self.title = title
        _minutes = minutes
        self.range = range
    }

    var body: some View {
        SettingsControlRow(title) {
            DatePicker(
                title,
                selection: date,
                in: TimeOfDay.date(range.lowerBound)...TimeOfDay.date(range.upperBound),
                displayedComponents: .hourAndMinute
            )
            .labelsHidden()
        }
    }

    private var date: Binding<Date> {
        Binding { TimeOfDay.date(minutes) } set: { minutes = TimeOfDay.minutes($0) }
    }
}
