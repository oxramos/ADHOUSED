import SwiftUI
import ADHOUSEDCore

struct WeeklyWinsSheet: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dismiss) private var dismiss

    let recap: WeeklyWinsRecap
    let members: [HouseholdMember]

    private var membersByID: [UUID: HouseholdMember] {
        Dictionary(uniqueKeysWithValues: members.map { ($0.id, $0) })
    }

    var body: some View {
        NavigationStack {
            ZStack {
                theme.canvasBackground.ignoresSafeArea()

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        // Hero Summary Card
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 10) {
                                ChoreIconBadgeView(
                                    iconSymbol: "omarchy:spark",
                                    tint: theme.freshColor,
                                    size: 46
                                )
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(theme.hudTag("LAST 7 DAYS"))
                                        .themeFont(.microTag, in: theme)
                                        .foregroundStyle(theme.freshColor)
                                    SalientText(
                                        recap.headline,
                                        style: .sectionTitle,
                                        color: theme.primaryInk
                                    )
                                }
                            }

                            Text(recap.subheadline)
                                .themeFont(.body, in: theme)
                                .foregroundStyle(theme.secondaryInk)
                                .fixedSize(horizontal: false, vertical: true)

                            HStack(spacing: 10) {
                                metricPill(
                                    label: "Wins",
                                    value: "\(recap.totalWinsThisWeek)",
                                    tint: theme.freshColor
                                )
                                metricPill(
                                    label: "Focus Time",
                                    value: "\(recap.totalFocusMinutesThisWeek)m",
                                    tint: theme.accentPrimary
                                )
                                if let freshest = recap.freshestRoom {
                                    metricPill(
                                        label: "Freshest Room",
                                        value: freshest.shortTitle,
                                        tint: theme.roomAccent(for: freshest)
                                    )
                                }
                            }
                        }
                        .padding(16)
                        .adhousedCard(highlightTint: theme.freshColor, leadingStripe: theme.freshColor)

                        // By Room Breakdown
                        if !recap.winsByRoom.isEmpty {
                            let maxCount = max(1, recap.winsByRoom.map(\.count).max() ?? 1)
                            VStack(alignment: .leading, spacing: 11) {
                                Text(theme.hudTag("WINS BY ROOM"))
                                    .themeFont(.microTag, in: theme)
                                    .foregroundStyle(theme.secondaryInk)

                                ForEach(recap.winsByRoom) { item in
                                    let roomTint = theme.roomAccent(for: item.room)
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Label(item.room.title, systemImage: item.room.symbolName)
                                                .themeFont(.captionStrong, in: theme)
                                                .foregroundStyle(theme.primaryInk)
                                            Spacer()
                                            Text("\(item.count)")
                                                .themeFont(.captionStrong, in: theme)
                                                .foregroundStyle(roomTint)
                                        }
                                        GeometryReader { geo in
                                            ZStack(alignment: .leading) {
                                                Capsule().fill(theme.canvasSecondary)
                                                Capsule()
                                                    .fill(roomTint)
                                                    .frame(width: max(12, geo.size.width * CGFloat(item.count) / CGFloat(maxCount)))
                                            }
                                        }
                                        .frame(height: 6)
                                    }
                                }
                            }
                            .padding(16)
                            .adhousedCard()
                        }

                        // By Household Member (only when >1 member)
                        if members.count > 1 && !recap.winsByMember.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text(theme.hudTag("HOUSEHOLD CONTRIBUTIONS"))
                                    .themeFont(.microTag, in: theme)
                                    .foregroundStyle(theme.secondaryInk)

                                ForEach(recap.winsByMember) { item in
                                    if let member = membersByID[item.memberID] {
                                        HStack {
                                            Text("\(member.emoji) \(member.displayName)")
                                                .themeFont(.bodyStrong, in: theme)
                                                .foregroundStyle(theme.primaryInk)
                                            Spacer()
                                            Text("\(item.count) \(item.count == 1 ? "win" : "wins")")
                                                .themeFont(.pillLabel, in: theme)
                                                .foregroundStyle(theme.accentPrimary)
                                        }
                                        .padding(.vertical, 4)
                                    }
                                }
                            }
                            .padding(16)
                            .adhousedCard()
                        }
                    }
                    .padding(18)
                }
            }
            .navigationTitle("Weekly Wins")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.heavy)
                }
            }
        }
        .presentationDetents([.fraction(0.82), .large])
        .presentationDragIndicator(.visible)
    }

    private func metricPill(label: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.uppercased())
                .themeFont(.microTag, in: theme)
                .foregroundStyle(theme.secondaryInk)
            Text(value)
                .themeFont(.subheadlineStrong, in: theme)
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 6 : 10, style: .continuous)
                .fill(theme.canvasSecondary)
        )
    }
}
