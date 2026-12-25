import ADHOUSEDCore
import SwiftUI

/// Someone else in the home: a name, an avatar to tap for another one, and a way to take them off again.
struct PersonCard: View {
    @Binding var person: PersonDraft
    let onRemove: () -> Void
    @State private var isChoosingAvatar = false
    @FocusState private var isNaming: Bool
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 12) {
            if dynamicTypeSize.isAccessibilitySize {
                HStack {
                    avatar
                    Spacer()
                    removeButton
                }
                nameField
            } else {
                HStack(spacing: 10) {
                    avatar
                    nameField
                    removeButton
                }
            }
            if isChoosingAvatar { AvatarPicker(selection: $person.emoji) }
        }
        .adCard(padding: 12, compact: true)
        .onAppear { isNaming = person.name.isEmpty }
    }

    private var avatar: some View {
        Button {
            withAnimation(.snappy) { isChoosingAvatar.toggle() }
        } label: {
            AvatarBadge(emoji: person.emoji, showsEditMark: true)
        }
        .buttonStyle(.pressableRow)
        .accessibilityLabel("Avatar, \(person.emoji)")
        .accessibilityHint("Shows others to choose from")
    }

    private var nameField: some View {
        TextField("Name", text: $person.name, prompt: Text("Their name"))
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .submitLabel(.done)
            .focused($isNaming)
            .themeFont(.body, in: theme)
            .adhousedInputField()
    }

    private var removeButton: some View {
        Button(action: onRemove) {
            Image(systemName: "xmark")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(theme.secondaryInk)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Remove \(person.trimmedName.isEmpty ? "this person" : person.trimmedName)")
    }
}

/// An emoji on a round tint, before the person it belongs to exists.
struct AvatarBadge: View {
    let emoji: String
    var showsEditMark = false
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        Text(emoji)
            .font(.system(size: 25))
            .frame(width: 46, height: 46)
            .background(theme.accentPrimary.opacity(0.16), in: .circle)
            .overlay(alignment: .bottomTrailing) {
                if showsEditMark { EditMark() }
            }
    }
}
