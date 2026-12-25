import ADHOUSEDCore
import SwiftUI

/// The version, what came with it, where the home is kept, and how to take it along or begin again.
struct AboutPage: View {
    var body: some View {
        SettingsForm {
            VersionCard()
            NewsSection()
            DataSection()
            SettingsCard {
                SettingsLinkRow(
                    "Start over",
                    detail: "Erase this home and set up a new one",
                    icon: .symbol("arrow.counterclockwise"),
                    to: .startOver
                )
            }
        }
        .navigationTitle(SettingsPage.about.title)
    }
}

private struct VersionCard: View {
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        RowOrColumn(spacing: 16) {
            Image(AppIconChoice.current.pictureName)
                .resizable()
                .frame(width: 64, height: 64)
                .clipShape(.rect(cornerRadius: 14.5, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("ADHOUSED")
                    .themeFont(.cardTitle, in: theme)
                    .foregroundStyle(theme.primaryInk)
                Text("Version \(AppVersion.number), build \(AppVersion.build)")
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                    .textSelection(.enabled)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .adCard()
        .accessibilityElement(children: .combine)
    }
}

private struct NewsSection: View {
    var body: some View {
        SettingsSection("New in 2.0") {
            SettingsCard {
                news("One chore to start with", "Today puts the next chore first. The rest waits below it.", "checklist")
                news(
                    "Your day on the Lock Screen",
                    "Chores stay in sight, and you can finish them right there.",
                    "platter.2.filled.iphone"
                )
                news("Timers you can see", "The time left is a shape that shrinks, with your steps below it.", "timer")
                if StepWriter.isAvailable {
                    news("Small steps", "Apple Intelligence can break a chore down when it's hard to start.", "sparkles")
                }
                news(
                    "Siri, widgets and Control Center",
                    "Add a chore, start a timer or see what's next from anywhere.",
                    "square.grid.2x2.fill"
                )
            }
        }
    }

    private func news(_ title: String, _ detail: String, _ systemImage: String) -> some View {
        SettingsRowLayout(title, detail: detail, icon: .symbol(systemImage))
            .accessibilityElement(children: .combine)
    }
}

private struct DataSection: View {
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        SettingsSection("Your data") {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(whereabouts)
                    Text("A copy is a file you can keep somewhere safe, or open on another iPhone.")
                }
                .themeFont(.body, in: theme)
                .foregroundStyle(theme.primaryInk)
                .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 4) {
                    SaveHomeCopyButton(kind: .secondary)
                    OpenHomeCopyButton()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .adCard()
        }
    }

    private var whereabouts: String {
        if preferences.isAcceptedCloudShareParticipant {
            return "Your home lives on this iPhone, and in the iCloud of the person who shared it with you."
        }
        if preferences.sharesHome {
            return "Your home lives on this iPhone and, because you share it, in your iCloud."
        }
        return "Your home lives on this iPhone. ADHOUSED puts it in your iCloud only if you share it."
    }
}
