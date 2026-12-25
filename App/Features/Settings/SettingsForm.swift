import ADHOUSEDCore
import SwiftUI

/// A settings page: sections of cards on the theme's canvas.
struct SettingsForm<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 32)
        }
        .scrollDismissesKeyboard(.interactively)
        .background { ThemedCanvas() }
        // One look fades into the next.
        .animation(.smooth(duration: 0.35), value: theme.preset)
        .animation(.smooth(duration: 0.35), value: theme.isDark)
    }
}

/// Part of a settings page: a heading, its content and, when it needs one, a plain explanation below.
struct SettingsSection<Content: View>: View {
    private let title: String
    private let note: String?
    private let content: Content

    init(_ title: String, note: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.note = note
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeading(title)
            content
            if let note {
                SettingsNote(note)
            }
        }
    }
}

/// Small print under a card, lined up with the text inside it.
struct SettingsNote: View {
    private let text: String
    @Environment(\.adhousedTheme) private var theme

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .themeFont(.caption, in: theme)
            .foregroundStyle(theme.secondaryInk)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
    }
}

/// Rows on one card, separated by hairlines.
struct SettingsCard<Rows: View>: View {
    @ViewBuilder let rows: Rows
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(spacing: 0) {
            Group(subviews: rows) { subviews in
                ForEach(subviews) { row in
                    if row.id != subviews.first?.id {
                        Divider()
                            .overlay(theme.hairline)
                            .padding(.leading, 16)
                    }
                    row
                }
            }
        }
        .adCard(padding: 0)
    }
}
