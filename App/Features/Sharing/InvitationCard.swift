import ADHOUSEDCore
import SwiftUI

/// What sharing means, said plainly before anyone gets a link, and the button that makes one.
struct InvitationCard: View {
    let isPreparing: Bool
    let isOffline: Bool
    let onInvite: () -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Look after your home together")
                .themeFont(.title, in: theme)
                .foregroundStyle(theme.primaryInk)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 14) {
                point("checklist", "Everyone sees the same chores, and who did what.")
                point("pencil", "Everyone can add, change and delete chores.")
                point("link", "Anyone who has the link can join, so send it only to people you'd give a key to.")
                point("arrow.down.app", "They need ADHOUSED on their iPhone before they open the link.")
            }
            VStack(spacing: 8) {
                Button(action: onInvite) {
                    InviteLabel(title: "Send an invitation", isPreparing: isPreparing, ink: theme.onAccentPrimary)
                }
                .buttonStyle(.ad(.primary, size: .large, expands: true))
                .disabled(isOffline)
                if isPreparing {
                    Text("The first time takes a moment.")
                        .themeFont(.caption, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                }
            }
        }
        .adCard(.focused)
    }

    private func point(_ systemImage: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: systemImage)
                .themeFont(.bodyStrong, in: theme)
                .foregroundStyle(theme.accentInk)
                .frame(minWidth: 26)
                .accessibilityHidden(true)
            Text(text)
                .themeFont(.body, in: theme)
                .foregroundStyle(theme.primaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The words on an invite button, which turn into progress while iCloud makes the link.
struct InviteLabel: View {
    let title: String
    let isPreparing: Bool
    let ink: Color

    var body: some View {
        if isPreparing {
            HStack(spacing: 10) {
                ProgressView().tint(ink)
                Text("Getting the link ready")
            }
        } else {
            Label(title, systemImage: "paperplane.fill")
        }
    }
}
