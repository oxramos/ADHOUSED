import SwiftUI
import SwiftData
import ADHOUSEDCore

struct FreshStartBanner: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext

    @Bindable var session: AppSessionViewModel
    @Bindable var prefs: ADHOUSEDPreferences
    let overdueCount: Int

    private var hasLongInactivityGap: Bool {
        guard let prev = prefs.previousAppOpenedAt else { return false }
        return Date().timeIntervalSince(prev) >= 4 * 86_400
    }

    private var isDismissedForNow: Bool {
        guard let until = prefs.freshStartDismissedUntil else { return false }
        return until > Date()
    }

    var shouldShow: Bool {
        guard !isDismissedForNow else { return false }
        return overdueCount >= 5 || (hasLongInactivityGap && overdueCount >= 2)
    }

    var body: some View {
        if shouldShow {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "leaf.arrow.triangle.circlepath")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(theme.warmingColor)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Rough stretch? Let's reset the board.")
                            .themeFont(.subheadlineStrong, in: theme)
                            .foregroundStyle(theme.primaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Spread \(overdueCount) waiting chores over the next few days (max 2 a day). Nothing gets deleted.")
                            .themeFont(.caption, in: theme)
                            .foregroundStyle(theme.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }

                HStack(spacing: 8) {
                    Button {
                        session.triggerFreshStartWithToast(in: modelContext)
                    } label: {
                        Text("Fresh Start")
                            .themeFont(.pillLabel, in: theme)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 40)
                    }
                    .buttonStyle(TactileActionButtonStyle(fill: theme.warmingColor, foreground: theme.onWarming))

                    Button {
                        HapticsEngine.shared.playMechanicalTap()
                        withAnimation(.easeInOut(duration: 0.2)) {
                            prefs.freshStartDismissedUntil = Date().addingTimeInterval(86_400)
                        }
                    } label: {
                        Text("Not now")
                            .themeFont(.pillLabel, in: theme)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 40)
                    }
                    .buttonStyle(TactileActionButtonStyle(fill: theme.cardElevatedSurface, foreground: theme.secondaryInk))
                }
            }
            .padding(14)
            .adhousedCard(highlightTint: theme.warmingColor, leadingStripe: theme.warmingColor, compact: true)
        }
    }
}
