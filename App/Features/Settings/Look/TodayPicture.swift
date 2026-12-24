import ADHOUSEDCore
import SwiftUI

/// Today on a small iPhone, drawn in the theme around it.
struct TodayPicture: View {
    var scale: CGFloat = 0.6
    /// Leaves out everything below the chore in focus.
    var isCompact = false
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        Miniature(scale: scale) {
            TodaySample(isCompact: isCompact)
        }
        .clipShape(shape)
        .background {
            shape
                .fill(theme.canvasBackground)
                .shadow(color: .black.opacity(theme.isDark ? 0.35 : 0.1), radius: 15, y: 10)
        }
        .overlay { shape.strokeBorder(theme.hairline, lineWidth: 1) }
        .frame(maxWidth: .infinity)
    }
}

/// The top of Today with made-up chores, put together from the pieces the real screen uses.
private struct TodaySample: View {
    let isCompact: Bool
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            upNext
            if !isCompact { later }
        }
        .padding(.horizontal, 18)
        .padding(.top, 24)
        .padding(.bottom, 22)
        .frame(width: 390)
        .background { ThemedCanvas() }
    }

    private var header: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Date.now, format: .dateTime.weekday(.wide).month(.wide).day())
                    .themeFont(.captionStrong, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                HeroTitle("3 left")
                Text("About 14 minutes")
                    .themeFont(.body, in: theme)
                    .foregroundStyle(theme.secondaryInk)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            ProgressRing(fraction: 0.4, lineWidth: 6)
                .frame(width: 58, height: 58)
                .overlay {
                    Text("2")
                        .themeFont(.sectionTitle, in: theme)
                        .foregroundStyle(theme.primaryInk)
                }
        }
    }

    private var upNext: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                FreshnessDial(iconSymbol: "dishwasher.fill", fill: 0, stage: .dueToday, size: 54)
                VStack(alignment: .leading, spacing: 3) {
                    SalientText("Load the dishwasher", style: .title)
                    facts("Due today", minutes: 5, room: .kitchen, color: theme.dueNowInk)
                }
            }
            HStack(spacing: 10) {
                Button("Done") {}
                    .buttonStyle(.ad(.primary, size: .large, expands: true))
                Button("Start 5 minutes") {}
                    .buttonStyle(.ad(.secondary, size: .large))
                    .fixedSize()
            }
        }
        .adCard(.focused)
    }

    private var later: some View {
        HStack(spacing: 14) {
            FreshnessDial(iconSymbol: "leaf.fill", fill: 0.8, stage: .fresh)
            VStack(alignment: .leading, spacing: 3) {
                SalientText("Water the plants")
                facts("Due in 3 days", minutes: 4, room: .living, color: theme.secondaryInk)
            }
            Spacer(minLength: 0)
            CheckCircle(isDone: false, color: theme.freshColor)
                .frame(width: 48)
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .padding(.vertical, 12)
        .adCard(padding: 0, compact: true)
    }

    private func facts(_ due: String, minutes: Int, room: RoomCategory, color: Color) -> some View {
        let status = Text(due).foregroundStyle(color).fontWeight(.semibold)
        return Text("\(status) · \(ChorePhrase.duration(minutes: minutes)) · \(room.title)")
            .themeFont(.caption, in: theme)
            .foregroundStyle(theme.secondaryInk)
    }
}
