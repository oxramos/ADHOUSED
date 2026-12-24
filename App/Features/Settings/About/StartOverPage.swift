import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Erases the home. It says what goes and what stays, suggests a copy first, and asks once more at the end.
struct StartOverPage: View {
    @Environment(AppSession.self) private var session
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext
    @Environment(\.adhousedTheme) private var theme
    @State private var isAsking = false
    /// Erasing waits until Settings is closed, because nothing here can be read any more once it's done.
    @State private var erasesWhenGone = false

    var body: some View {
        SettingsForm {
            consequences
            copyCard
            eraseButton
        }
        .navigationTitle("Start over")
        .onDisappear {
            if erasesWhenGone { session.startOver(in: modelContext) }
        }
    }

    private var consequences: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Back to an empty home")
                .themeFont(.title, in: theme)
                .foregroundStyle(theme.primaryInk)
                .accessibilityAddTraits(.isHeader)
            Group {
                Text("Your chores, everything you've done, the people and your breaks are erased from this iPhone. Your theme and other settings stay.")
                if let effectOnOthers { Text(effectOnOthers) }
            }
            .themeFont(.body, in: theme)
            .foregroundStyle(theme.secondaryInk)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var effectOnOthers: String? {
        if preferences.isAcceptedCloudShareParticipant {
            return "The home you joined goes on without this iPhone. Nothing is erased for the others."
        }
        if preferences.sharesHome {
            return "The people you share with keep their chores, but their iPhones no longer follow each other."
        }
        return nil
    }

    private var copyCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Keep a copy first")
                    .themeFont(.cardTitle, in: theme)
                    .foregroundStyle(theme.primaryInk)
                Text("If you change your mind, open the copy and your chores are back.")
                    .themeFont(.body, in: theme)
                    .foregroundStyle(theme.secondaryInk)
            }
            .fixedSize(horizontal: false, vertical: true)
            SaveHomeCopyButton(kind: .primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .adCard()
    }

    private var eraseButton: some View {
        Button("Erase everything") { isAsking = true }
            .buttonStyle(.ad(.destructive, expands: true))
            .confirmationDialog("Erase everything?", isPresented: $isAsking, titleVisibility: .visible) {
                Button("Erase everything", role: .destructive) {
                    erasesWhenGone = true
                    session.sheet = nil
                }
            } message: {
                Text("Without a copy there's no way to get it back.")
            }
    }
}
