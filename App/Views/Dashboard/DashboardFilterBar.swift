import SwiftUI
import ADHOUSEDCore

struct DashboardFilterBar: View {
    @Environment(\.adhousedTheme) private var theme

    @Bindable var session: AppSessionViewModel
    @Bindable var prefs: ADHOUSEDPreferences
    let members: [HouseholdMember]
    let snapshot: DashboardSnapshot

    private var hasActiveFilters: Bool {
        session.selectedRoom != nil || session.lowSpoonsFilterEnabled || (members.count > 1 && session.showEveryoneChores)
    }

    var body: some View {
        let populatedRooms = snapshot.populatedRooms

        VStack(alignment: .leading, spacing: 9) {
            if !prefs.quietModeEnabled {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        // Compact View & Layout Menu (replaces separate top filter header row)
                        Menu {
                            Section("Layout") {
                                ForEach(LayoutUsabilityMode.allCases) { mode in
                                    Button {
                                        HapticsEngine.shared.playMechanicalTap()
                                        withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
                                            prefs.layoutMode = mode
                                        }
                                    } label: {
                                        Label(
                                            mode.title,
                                            systemImage: prefs.layoutMode == mode ? "checkmark.circle.fill" : mode.symbolName
                                        )
                                    }
                                }
                            }
                            if !populatedRooms.isEmpty {
                                Section("Room Overview") {
                                    Button {
                                        HapticsEngine.shared.playMechanicalTap()
                                        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                            session.showRoomHealthGrid.toggle()
                                        }
                                    } label: {
                                        Label(
                                            session.showRoomHealthGrid ? "Hide Room Grid" : "Show Room Grid",
                                            systemImage: "square.grid.2x2"
                                        )
                                    }
                                }
                            }
                            if hasActiveFilters {
                                Divider()
                                Button(role: .destructive) {
                                    HapticsEngine.shared.playMechanicalTap()
                                    withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                                        session.selectedRoom = nil
                                        session.lowSpoonsFilterEnabled = false
                                        session.showEveryoneChores = false
                                    }
                                } label: {
                                    Label("Reset All Filters", systemImage: "xmark.circle")
                                }
                            }
                        } label: {
                            HStack(spacing: 4.5) {
                                Image(systemName: prefs.layoutMode.symbolName)
                                    .font(.system(size: 10.5, weight: .bold))
                                Text("View")
                                    .themeFont(.pillLabel, in: theme)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 8, weight: .bold))
                            }
                            .foregroundStyle(theme.primaryInk)
                            .padding(.horizontal, 10)
                            .frame(height: 34)
                            .background(
                                RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 6 : 99, style: .continuous)
                                    .fill(theme.canvasSecondary)
                            )
                            .overlay {
                                RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 6 : 99, style: .continuous)
                                    .strokeBorder(theme.borderInk.opacity(0.7), lineWidth: 0.8)
                            }
                        }
                        .accessibilityLabel("Layout and view options")

                        if hasActiveFilters {
                            Button {
                                HapticsEngine.shared.playMechanicalTap()
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                                    session.selectedRoom = nil
                                    session.lowSpoonsFilterEnabled = false
                                    session.showEveryoneChores = false
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 10.5, weight: .bold))
                                    Text("Reset")
                                        .themeFont(.pillLabel, in: theme)
                                }
                                .padding(.horizontal, 10)
                                .frame(height: 34)
                            }
                            .buttonStyle(TactileActionButtonStyle(fill: theme.dueNowColor, foreground: theme.onDueNow))
                        }

                        // All Chores Pill
                        let isAllSelected = session.selectedRoom == nil && !session.lowSpoonsFilterEnabled
                        Button {
                            HapticsEngine.shared.playMechanicalTap()
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                                session.selectedRoom = nil
                                session.lowSpoonsFilterEnabled = false
                            }
                        } label: {
                            Text("All Rooms")
                                .themeFont(.pillLabel, in: theme)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                                .padding(.horizontal, 12)
                                .frame(height: 34)
                        }
                        .buttonStyle(
                            TactileActionButtonStyle(
                                fill: isAllSelected ? theme.accentPrimary : theme.cardSurface,
                                foreground: isAllSelected ? theme.onAccentPrimary : theme.primaryInk
                            )
                        )

                        // Quick & Easy (<=5m) Filter
                        Button {
                            HapticsEngine.shared.playMechanicalTap()
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                                session.lowSpoonsFilterEnabled.toggle()
                            }
                        } label: {
                            HStack(spacing: 4.5) {
                                Image(systemName: "bolt.fill")
                                    .font(.system(size: 10, weight: .bold))
                                Text("≤5m Easy")
                                    .themeFont(.pillLabel, in: theme)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                            .padding(.horizontal, 11)
                            .frame(height: 34)
                        }
                        .buttonStyle(
                            TactileActionButtonStyle(
                                fill: session.lowSpoonsFilterEnabled ? theme.freshColor : theme.cardSurface,
                                foreground: session.lowSpoonsFilterEnabled ? theme.onFresh : theme.primaryInk
                            )
                        )

                        // Household Turn Filter (When >1 Member)
                        if members.count > 1 {
                            Button {
                                HapticsEngine.shared.playMechanicalTap()
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                                    session.showEveryoneChores.toggle()
                                }
                            } label: {
                                HStack(spacing: 4.5) {
                                    Image(systemName: session.showEveryoneChores ? "person.2.fill" : "person.fill")
                                        .font(.system(size: 10, weight: .bold))
                                    Text(session.showEveryoneChores ? "Everyone" : "My Turn")
                                        .themeFont(.pillLabel, in: theme)
                                        .lineLimit(1)
                                        .fixedSize(horizontal: true, vertical: false)
                                }
                                .padding(.horizontal, 11)
                                .frame(height: 34)
                            }
                            .buttonStyle(
                                TactileActionButtonStyle(
                                    fill: session.showEveryoneChores ? theme.accentSecondary : theme.cardSurface,
                                    foreground: session.showEveryoneChores ? theme.onAccentSecondary : theme.primaryInk
                                )
                            )
                        }

                        // Individual Populated Room Pills
                        ForEach(populatedRooms) { room in
                            let isSelected = session.selectedRoom == room
                            let health = snapshot.roomHealthByRoom[room] ?? (1.0, 0, 0)
                            let roomTint = theme.roomAccent(for: room)
                            let onRoomTint = theme.onRoomAccent(for: room)

                            Button {
                                HapticsEngine.shared.playMechanicalTap()
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                                    session.selectedRoom = isSelected ? nil : room
                                }
                            } label: {
                                HStack(spacing: 5.5) {
                                    if theme.isTerminalHUD || prefs.iconStylePreference == .omarchyPixelHUD {
                                        StylizedVectorGlyphView(
                                            glyphKey: String(room.omarchyIconKey.dropFirst("omarchy:".count)),
                                            primaryColor: isSelected ? onRoomTint : roomTint,
                                            secondaryColor: isSelected ? onRoomTint.opacity(0.85) : theme.accentSecondary,
                                            glyphSize: 14.5
                                        )
                                    } else {
                                        Image(systemName: room.symbolName)
                                            .font(.system(size: 11.5, weight: .bold))
                                            .foregroundStyle(isSelected ? onRoomTint : roomTint)
                                    }

                                    Text(room.shortTitle)
                                        .themeFont(.pillLabel, in: theme)
                                        .lineLimit(1)
                                        .fixedSize(horizontal: true, vertical: false)

                                    if health.dueCount > 0 {
                                        Text("\(health.dueCount)")
                                            .themeFont(.microTag, in: theme)
                                            .foregroundStyle(isSelected ? roomTint : theme.onDueNow)
                                            .padding(.horizontal, 5.5)
                                            .padding(.vertical, 1.5)
                                            .background(
                                                Capsule().fill(isSelected ? onRoomTint : theme.dueNowColor)
                                            )
                                            .fixedSize()
                                    }
                                }
                                .padding(.horizontal, 11.5)
                                .frame(height: 34)
                            }
                            .buttonStyle(
                                TactileActionButtonStyle(
                                    fill: isSelected ? roomTint : theme.cardSurface,
                                    foreground: isSelected ? onRoomTint : theme.primaryInk
                                )
                            )
                        }
                    }
                    .padding(.vertical, 2)
                }
            } else if hasActiveFilters {
                Button {
                    HapticsEngine.shared.playMechanicalTap()
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                        session.selectedRoom = nil
                        session.lowSpoonsFilterEnabled = false
                        session.showEveryoneChores = false
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "xmark.circle.fill")
                        Text("Clear Active Filter")
                    }
                    .themeFont(.pillLabel, in: theme)
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                }
                .buttonStyle(TactileActionButtonStyle(fill: theme.accentPrimary, foreground: theme.onAccentPrimary))
            }

            if session.showRoomHealthGrid && !prefs.quietModeEnabled && !populatedRooms.isEmpty {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(populatedRooms) { room in
                        roomOverviewCard(for: room)
                    }
                }
                .padding(.top, 4)
            }
        }
    }

    private func roomOverviewCard(for room: RoomCategory) -> some View {
        let health = snapshot.roomHealthByRoom[room] ?? (1.0, 0, 0)
        let isSelected = session.selectedRoom == room
        let roomColor = theme.roomAccent(for: room)

        return Button {
            HapticsEngine.shared.playMechanicalTap()
            withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
                session.selectedRoom = isSelected ? nil : room
            }
        } label: {
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    ChoreIconBadgeView(iconSymbol: room.symbolName, tint: roomColor, size: 34)
                    Spacer()
                    if health.dueCount > 0 {
                        Text("\(health.dueCount) due")
                            .themeFont(.microTag, in: theme)
                            .foregroundStyle(theme.onDueNow)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(theme.dueNowColor))
                            .fixedSize()
                    } else {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(theme.freshColor)
                            .font(.system(size: 15, weight: .bold))
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(room.title)
                        .themeFont(.subheadlineStrong, in: theme)
                        .foregroundStyle(theme.primaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(health.totalCount) \(health.totalCount == 1 ? "chore" : "chores")")
                        .themeFont(.caption, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(theme.canvasSecondary)
                        Capsule()
                            .fill(health.dueCount > 0 ? theme.dueNowColor : roomColor)
                            .frame(width: max(8, geo.size.width * health.averageFill))
                    }
                }
                .frame(height: 5)
            }
            .padding(12)
            .adhousedCard(highlightTint: isSelected ? roomColor : nil, compact: true)
        }
        .buttonStyle(.plain)
    }
}
