import ADHOUSEDCore
import SwiftUI

/// Every icon a chore can have. The ones that fit its name come first, then everything by subject, and any emoji.
struct IconPickerSheet: View {
    private let selection: String
    private let title: String
    private let room: RoomCategory
    private let onPick: (String) -> Void
    @State private var query = ""
    @AppStorage("recentChoreIcons") private var recent = RecentIcons()
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(ADHOUSEDPreferences.self) private var preferences

    /// - Parameters:
    ///   - selection: The icon the chore has now.
    ///   - title: The chore's name, which decides what is suggested.
    init(selection: String, title: String, room: RoomCategory, onPick: @escaping (String) -> Void) {
        self.selection = selection
        self.title = title
        self.room = room
        self.onPick = onPick
    }

    var body: some View {
        let shelf = IconShelf(usesOmarchyGlyphs: usesOmarchyGlyphs)
        let words = query.trimmingCharacters(in: .whitespaces)
        NavigationStack {
            SettingsForm {
                if words.isEmpty {
                    everything(on: shelf)
                } else {
                    results(for: words, on: shelf)
                }
            }
            .navigationTitle("Choose an icon")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search icons")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
    }

    @ViewBuilder
    private func everything(on shelf: IconShelf) -> some View {
        let suggested = shelf.suggestions(for: title, in: room)
        let others = recent.ids.filter { id in !suggested.contains { shelf.looksTheSame($0.id, id) } }
        SettingsSection("Suggested") { grid(suggested, on: shelf) }
        if !others.isEmpty {
            SettingsSection("Used before") { grid(shelf.icons(others), on: shelf) }
        }
        ForEach(shelf.groups) { group in
            SettingsSection(group.title) { grid(group.icons, on: shelf) }
        }
        AnyEmojiField(onPick: pick)
    }

    @ViewBuilder
    private func results(for words: String, on shelf: IconShelf) -> some View {
        let matches = shelf.matches(for: words)
        if matches.isEmpty {
            EmptyStateView(
                systemImage: "magnifyingglass",
                title: "No icon for “\(words)”",
                message: "Try a simpler word, or use an emoji."
            )
            AnyEmojiField(onPick: pick)
        } else {
            grid(matches, on: shelf)
        }
    }

    private func grid(_ icons: [ChoreIconChoice], on shelf: IconShelf) -> some View {
        IconGrid(
            icons: icons,
            tint: theme.roomInk(for: room),
            isCurrent: { shelf.looksTheSame($0, selection) },
            pick: pick
        )
    }

    /// Decided the same way the icon itself decides it.
    private var usesOmarchyGlyphs: Bool {
        switch preferences.iconStylePreference {
        case .omarchyPixelHUD: true
        case .autoTheme: theme.isTerminalHUD
        default: false
        }
    }

    private func pick(_ id: String) {
        HapticsEngine.shared.playMechanicalTap()
        recent.add(id)
        onPick(id)
        dismiss()
    }
}

private struct IconGrid: View {
    let icons: [ChoreIconChoice]
    let tint: Color
    let isCurrent: (String) -> Bool
    let pick: (String) -> Void
    @ScaledMetric(relativeTo: .body) private var scaledSize = 50.0

    var body: some View {
        // Icons don't have to grow as much as text to be clear.
        let size = min(scaledSize, 88)
        LazyVGrid(columns: [GridItem(.adaptive(minimum: size), spacing: 14)], spacing: 14) {
            ForEach(icons) { icon in
                let isChosen = isCurrent(icon.id)
                Button { pick(icon.id) } label: {
                    ChoreIconBadgeView(iconSymbol: icon.id, tint: tint, size: size)
                        .chosenMark(isChosen, cornerRadius: size * 0.3)
                }
                .buttonStyle(.pressableRow)
                .accessibilityLabel(icon.label)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
        .adCard()
    }
}
