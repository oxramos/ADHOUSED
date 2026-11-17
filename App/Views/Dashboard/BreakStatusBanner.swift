import SwiftUI
import SwiftData
import ADHOUSEDCore

struct BreakStatusBanner: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext

    @Bindable var session: AppSessionViewModel
    @Bindable var prefs: ADHOUSEDPreferences
    let household: Household?

    var body: some View {
        if let activeBreak = prefs.activeVacationBreak() {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: activeBreak.iconSymbol)
                        .font(.title3)
                        .foregroundStyle(theme.warmingColor)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(activeBreak.title) — Chores & Alerts Paused")
                            .themeFont(.subheadlineStrong, in: theme)
                            .foregroundStyle(theme.primaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(activeBreak.formattedRangeSummary())
                            .themeFont(.captionStrong, in: theme)
                            .foregroundStyle(theme.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }

                HStack(spacing: 8) {
                    Button {
                        HapticsEngine.shared.playMechanicalTap()
                        session.presentingVacationBreakSheet = true
                    } label: {
                        Text("Edit Dates")
                            .themeFont(.pillLabel, in: theme)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                    }
                    .buttonStyle(TactileActionButtonStyle(fill: theme.cardElevatedSurface, foreground: theme.primaryInk))

                    Button {
                        HapticsEngine.shared.playMechanicalTap()
                        try? TaskActionService.clearAwayPause(in: modelContext)
                    } label: {
                        Text("I'm Back")
                            .themeFont(.pillLabel, in: theme)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 7)
                    }
                    .buttonStyle(TactileActionButtonStyle(fill: theme.warmingColor, foreground: theme.onWarming))
                }
            }
            .padding(13)
            .adhousedCard(highlightTint: theme.warmingColor, leadingStripe: theme.warmingColor, compact: true)
        } else if let household, let pauseUntil = household.awayPauseUntil, pauseUntil > .now {
            HStack(spacing: 12) {
                Image(systemName: "pause.circle.fill")
                    .font(.title3)
                    .foregroundStyle(theme.warmingColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Reminders Paused")
                        .themeFont(.subheadlineStrong, in: theme)
                        .foregroundStyle(theme.primaryInk)
                    Text("Resumes at \(pauseUntil.formatted(date: .abbreviated, time: .shortened))")
                        .themeFont(.caption, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Button {
                    HapticsEngine.shared.playMechanicalTap()
                    try? TaskActionService.clearAwayPause(in: modelContext)
                } label: {
                    Text("Resume")
                        .themeFont(.pillLabel, in: theme)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                }
                .buttonStyle(TactileActionButtonStyle(fill: theme.warmingColor, foreground: theme.onWarming))
            }
            .padding(13)
            .adhousedCard(highlightTint: theme.warmingColor, leadingStripe: theme.warmingColor, compact: true)
        } else if let upcoming = prefs.nextUpcomingVacationBreak() {
            HStack(spacing: 12) {
                Image(systemName: "calendar.badge.clock")
                    .font(.title3)
                    .foregroundStyle(theme.accentPrimary)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Upcoming Break: \(upcoming.title)")
                        .themeFont(.subheadlineStrong, in: theme)
                        .foregroundStyle(theme.primaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(upcoming.formattedRangeSummary())
                        .themeFont(.caption, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Button {
                    HapticsEngine.shared.playMechanicalTap()
                    session.presentingVacationBreakSheet = true
                } label: {
                    Text("Edit")
                        .themeFont(.pillLabel, in: theme)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                }
                .buttonStyle(TactileActionButtonStyle(fill: theme.cardElevatedSurface, foreground: theme.primaryInk))
            }
            .padding(13)
            .adhousedCard(highlightTint: theme.accentPrimary, compact: true)
        }
    }
}
