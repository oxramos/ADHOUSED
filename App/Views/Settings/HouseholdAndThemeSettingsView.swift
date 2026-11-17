import SwiftUI
import SwiftData
import ADHOUSEDCore
#if canImport(WidgetKit)
import WidgetKit
#endif
#if canImport(UIKit)
import UIKit
#endif

struct HouseholdAndThemeSettingsView: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query private var households: [Household]
    @Query(sort: \HouseholdMember.sortOrder) private var members: [HouseholdMember]
    @Query private var tasks: [ChoreTask]

    @Bindable var session: AppSessionViewModel
    @Bindable var prefs: ADHOUSEDPreferences

    @State private var customizingPreset: ThemePreset? = nil
    @State private var showingPartnerSharing: Bool = false
    @State private var showingVacationBreakSheet: Bool = false
    @State private var statusBannerMessage: String? = nil
    @State private var currentAlternateIconName: String? = nil
    @State private var showAllThemes: Bool = false

    private struct AppIconChoiceItem: Identifiable {
        let iconName: String?
        let label: String
        let previewBg: String
        let borderColors: [String]
        let bandColors: [String]
        var id: String { iconName ?? "default" }
    }

    private let appIconChoices: [AppIconChoiceItem] = [
        AppIconChoiceItem(
            iconName: nil,
            label: "Cyber-Home",
            previewBg: "#0F1322",
            borderColors: ["#34D399", "#38BDF8", "#818CF8"],
            bandColors: ["#A7F3D0", "#34D399", "#38BDF8", "#818CF8"]
        ),
        AppIconChoiceItem(
            iconName: "AppIconOmarchyTokyo",
            label: "Tokyo Night",
            previewBg: "#151621",
            borderColors: ["#7DCFFF", "#7AA2F7", "#BB9AF7"],
            bandColors: ["#E0E8FF", "#7DCFFF", "#7AA2F7", "#BB9AF7"]
        ),
        AppIconChoiceItem(
            iconName: "AppIconOmarchyCatppuccin",
            label: "Catppuccin",
            previewBg: "#181825",
            borderColors: ["#F5C2E7", "#CBA6F7", "#FAB387"],
            bandColors: ["#F5E0DC", "#F5C2E7", "#CBA6F7", "#FAB387"]
        ),
        AppIconChoiceItem(
            iconName: "AppIconOmarchyMatte",
            label: "Matte Black",
            previewBg: "#08090C",
            borderColors: ["#34D399", "#10B981", "#38BDF8"],
            bandColors: ["#D1FAE5", "#34D399", "#10B981", "#059669"]
        ),
        AppIconChoiceItem(
            iconName: "AppIconOmarchyAmber",
            label: "Solar Amber",
            previewBg: "#181008",
            borderColors: ["#FAEE68", "#E8AC3F", "#FE5E35"],
            bandColors: ["#FFF6BA", "#FAEE68", "#F5B841", "#FE5E35"]
        ),
        AppIconChoiceItem(
            iconName: "AppIconOmarchyCyberpunk",
            label: "Cyberpunk",
            previewBg: "#110622",
            borderColors: ["#00F0FF", "#9D4EDD", "#FF2A85"],
            bandColors: ["#00F0FF", "#B5179E", "#FF2A85", "#FFBE0B"]
        ),
        AppIconChoiceItem(
            iconName: "AppIconQuattroMinimal",
            label: "Quattro Slate",
            previewBg: "#151A24",
            borderColors: ["#E2E8F0", "#94A3B8", "#64748B"],
            bandColors: ["#F8FAFC", "#CBD5E1", "#94A3B8", "#64748B"]
        ),
        AppIconChoiceItem(
            iconName: "AppIconQuietLinen",
            label: "Quiet Linen",
            previewBg: "#EDE7D9",
            borderColors: ["#4C755D", "#8F7E68", "#B8644B"],
            bandColors: ["#6B967D", "#4C755D", "#8C7A65", "#B8644B"]
        )
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                theme.canvasBackground.ignoresSafeArea()

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        if let msg = statusBannerMessage {
                            Text(msg)
                                .themeFont(.captionStrong, in: theme)
                                .foregroundStyle(theme.primaryInk)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .adhousedCard(highlightTint: theme.accentPrimary, leadingStripe: theme.accentPrimary, compact: true)
                        }

                        partnerAndCloudSummaryCard

                        settingsHubGroupHeader("APPEARANCE & PERSONALIZATION")

                        NavigationLink {
                            settingsSubpage(title: "Themes & Colors") {
                                themeStudioGallerySection
                            }
                        } label: {
                            settingsHubRow(
                                icon: "paintpalette.fill",
                                tint: theme.accentPrimary,
                                title: "Color Themes & Customizer",
                                subtitle: "\(prefs.themePreset.title) · \(prefs.colorSchemePreference.title)"
                            )
                        }
                        .buttonStyle(.plain)

                        NavigationLink {
                            settingsSubpage(title: "Icons & App Icon") {
                                iconFlavorAndAppIconSection
                            }
                        } label: {
                            settingsHubRow(
                                icon: "square.grid.2x2.fill",
                                tint: theme.accentSecondary,
                                title: "Icon Style & Home Screen Icon",
                                subtitle: prefs.iconStylePreference.title
                            )
                        }
                        .buttonStyle(.plain)

                        settingsHubGroupHeader("FOCUS & ACCESSIBILITY")

                        NavigationLink {
                            settingsSubpage(title: "Focus & Layout") {
                                quietAndLayoutSection
                            }
                        } label: {
                            settingsHubRow(
                                icon: "eye.fill",
                                tint: theme.freshColor,
                                title: "Quiet Mode, Layout & Reading",
                                subtitle: "\(prefs.quietModeEnabled ? "Quiet Mode On" : prefs.layoutMode.title)\(prefs.bionicReadingEnabled ? " · Bold Word Starts" : "")"
                            )
                        }
                        .buttonStyle(.plain)

                        settingsHubGroupHeader("REMINDERS & BREAKS")

                        NavigationLink {
                            settingsSubpage(title: "Reminders & Weekly Ping") {
                                VStack(alignment: .leading, spacing: 16) {
                                    daytimeReminderWindowSection
                                    openChoresDigestSection
                                }
                            }
                        } label: {
                            settingsHubRow(
                                icon: "bell.badge.fill",
                                tint: theme.dueNowColor,
                                title: "Daytime Hours & Weekly Summary",
                                subtitle: "\(NagBudgetScheduler.shared.scheduledSlotCount) alerts scheduled · \(prefs.openChoresDigestConfig.summaryText)"
                            )
                        }
                        .buttonStyle(.plain)

                        vacationAndBreakSection
                    }
                    .padding(18)
                }
            }
            .navigationTitle("Home & Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.heavy)
                }
            }
            .sheet(item: $customizingPreset) { preset in
                ThemeColorCustomizerSheet(preset: preset, prefs: prefs)
            }
            .sheet(isPresented: $showingPartnerSharing) {
                PartnerSharingSheet(session: session, prefs: prefs)
                    .themedSheet(theme)
            }
            .sheet(isPresented: $showingVacationBreakSheet) {
                VacationBreakSheet(session: session, prefs: prefs)
                    .themedSheet(theme)
            }
            .onAppear {
                #if canImport(UIKit)
                currentAlternateIconName = UIApplication.shared.alternateIconName
                #endif
                HouseholdCloudSyncService.shared.refreshAvailability()
            }
        }
    }

    private func settingsHubGroupHeader(_ title: String) -> some View {
        Text(theme.hudTag(title))
            .themeFont(.microTag, in: theme)
            .foregroundStyle(theme.secondaryInk)
            .padding(.top, 4)
    }

    private func settingsHubRow(icon: String, tint: Color, title: String, subtitle: String) -> some View {
        HStack(spacing: 12) {
            ChoreIconBadgeView(iconSymbol: icon, tint: tint, size: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .themeFont(.subheadlineStrong, in: theme)
                    .foregroundStyle(theme.primaryInk)
                Text(subtitle)
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                    .lineLimit(2)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(theme.secondaryInk)
        }
        .padding(13)
        .frame(minHeight: 62)
        .adhousedCard(compact: true)
    }

    private func settingsSubpage<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        ZStack {
            theme.canvasBackground.ignoresSafeArea()
            ScrollView(.vertical, showsIndicators: false) {
                content()
                    .padding(18)
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - 1. Partner & iCloud Sharing Quick Card

    private var partnerAndCloudSummaryCard: some View {
        let householdName = households.first?.name ?? "Our Home"

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ChoreIconBadgeView(
                    iconSymbol: "icloud.and.arrow.up.fill",
                    tint: theme.accentPrimary,
                    size: 40
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(householdName)
                        .themeFont(.cardTitle, in: theme)
                        .foregroundStyle(theme.primaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(members.count) \(members.count == 1 ? "person" : "people") · Share via iCloud with your partner")
                        .themeFont(.caption, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
            }

            if !members.isEmpty {
                FlowChipLayout(horizontalSpacing: 7, verticalSpacing: 7) {
                    ForEach(members) { member in
                        let isCurrent = prefs.activeMemberID == member.id
                        Button {
                            HapticsEngine.shared.playMechanicalTap()
                            prefs.activeMemberID = member.id
                            session.refreshWidgetsAndReminders(in: modelContext)
                        } label: {
                            HStack(spacing: 5) {
                                Text(member.emoji)
                                Text(member.displayName)
                                if isCurrent {
                                    Text("· You")
                                        .opacity(0.85)
                                }
                            }
                            .themeFont(.pillLabel, in: theme)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: theme.pillCornerRadius, style: .continuous)
                                    .fill(isCurrent ? theme.accentPrimary : theme.canvasSecondary)
                            )
                            .foregroundStyle(isCurrent ? theme.onAccentPrimary : theme.primaryInk)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Button {
                HapticsEngine.shared.playMechanicalTap()
                showingPartnerSharing = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "person.2.badge.gearshape.fill")
                    Text("Partner iCloud Sharing, Names & Home Setup…")
                        .fixedSize(horizontal: false, vertical: true)
                }
                .themeFont(.subheadlineStrong, in: theme)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }
            .buttonStyle(TactileActionButtonStyle(fill: theme.accentPrimary, foreground: theme.onAccentPrimary))
        }
        .padding(15)
        .adhousedCard(highlightTint: theme.accentPrimary)
    }

    // MARK: - 2. Quiet / Minimal Mode & Screen Layout

    private var quietAndLayoutSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(theme.hudTag("QUIET / MINIMAL VIEW & LAYOUT"))
                .themeFont(.microTag, in: theme)
                .foregroundStyle(theme.secondaryInk)

            Toggle(isOn: $prefs.quietModeEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Quiet / Minimal Screen Mode")
                        .themeFont(.subheadlineStrong, in: theme)
                        .foregroundStyle(theme.primaryInk)
                    Text("Hides extra meters, filters, and stats into a calm checklist. Also toggleable anytime via the **Quiet** button in the top-right header.")
                        .themeFont(.caption, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(theme.accentPrimary)

            VStack(alignment: .leading, spacing: 6) {
                Text("Header Display Lettering")
                    .themeFont(.captionStrong, in: theme)
                    .foregroundStyle(theme.primaryInk)

                Picker("Header Lettering", selection: $prefs.displayLetteringStyle) {
                    ForEach(DisplayLetteringStyle.allCases) { styleOpt in
                        Text(styleOpt.title).tag(styleOpt)
                    }
                }
                .pickerStyle(.segmented)

                Text(prefs.displayLetteringStyle.subtitle)
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Standard Dashboard Layout")
                    .themeFont(.captionStrong, in: theme)
                    .foregroundStyle(theme.primaryInk)

                Picker("Layout", selection: $prefs.layoutMode) {
                    ForEach(LayoutUsabilityMode.allCases) { mode in
                        Text(mode.shortLabel).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }

            Toggle(isOn: $prefs.bionicReadingEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Bold Word Starts (Faster Scanning)")
                        .themeFont(.subheadlineStrong, in: theme)
                        .foregroundStyle(theme.primaryInk)
                    SalientText(
                        "Highlights the beginning of words to guide your eyes smoothly",
                        bionicEnabled: prefs.bionicReadingEnabled,
                        style: .caption,
                        color: theme.secondaryInk
                    )
                }
            }
            .tint(theme.accentPrimary)

            Toggle(isOn: $prefs.hapticsEnabled) {
                Text("Tactile Haptic Feedback")
                    .themeFont(.subheadlineStrong, in: theme)
                    .foregroundStyle(theme.primaryInk)
            }
            .tint(theme.accentPrimary)
        }
        .padding(15)
        .adhousedCard()
    }

    // MARK: - 3. Expanded 21-Theme Gallery + Per-Theme Color Customizer

    private var themeStudioGallerySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(theme.hudTag("COLOR THEMES & CUSTOMIZATION"))
                    .themeFont(.microTag, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                Spacer()
                Text(showAllThemes ? "\(ThemePreset.allCases.count) Themes" : "6 Curated")
                    .themeFont(.captionStrong, in: theme)
                    .foregroundStyle(theme.accentPrimary)
            }

            Picker("Theme Collection", selection: $showAllThemes) {
                Text("Recommended (6)").tag(false)
                Text("All \(ThemePreset.allCases.count) Themes").tag(true)
            }
            .pickerStyle(.segmented)

            VStack(alignment: .leading, spacing: 6) {
                Picker("Appearance", selection: $prefs.colorSchemePreference) {
                    ForEach(ColorSchemePreference.allCases) { opt in
                        Text(opt.title).tag(opt)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: prefs.colorSchemePreference) { _, _ in
                    #if canImport(WidgetKit)
                    WidgetCenter.shared.reloadAllTimelines()
                    #endif
                }

                Text("Tap any theme to apply it, or tap the palette button on any row to tweak its background, card, text, and accent colors.")
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Quick shortcut to customize the currently active theme
            Button {
                HapticsEngine.shared.playMechanicalTap()
                customizingPreset = prefs.themePreset
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "paintpalette.fill")
                    Text("Customize Colors for \(prefs.themePreset.title)…")
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                }
                .themeFont(.captionStrong, in: theme)
                .padding(.horizontal, 13)
                .padding(.vertical, 11)
                .background(
                    RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 8 : 12, style: .continuous)
                        .fill(theme.accentPrimary.opacity(0.15))
                )
                .foregroundStyle(theme.accentPrimary)
            }
            .buttonStyle(.plain)

            if showAllThemes {
                ForEach(ThemeFamily.allCases) { family in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(family.sectionHeader)
                            .themeFont(.microTag, in: theme)
                            .foregroundStyle(theme.accentPrimary)
                            .padding(.top, 6)

                        ForEach(family.presets) { preset in
                            themeGalleryRow(preset)
                        }
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("CURATED FAVORITES")
                        .themeFont(.microTag, in: theme)
                        .foregroundStyle(theme.accentPrimary)
                        .padding(.top, 4)

                    if !ThemePreset.recommendedPresets.contains(prefs.themePreset) {
                        themeGalleryRow(prefs.themePreset)
                    }
                    ForEach(ThemePreset.recommendedPresets) { preset in
                        themeGalleryRow(preset)
                    }
                }
            }
        }
        .padding(15)
        .adhousedCard()
    }

    private func themeGalleryRow(_ preset: ThemePreset) -> some View {
        let selected = prefs.themePreset == preset
        let hasCustomColors = prefs.colorOverrides(for: preset).hasAnyCustomization
        let itemRadius: CGFloat = theme.isTerminalHUD ? 8 : 14

        return HStack(spacing: 10) {
            Button {
                HapticsEngine.shared.playMechanicalTap()
                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                    prefs.selectThemePreset(preset)
                }
                #if canImport(WidgetKit)
                WidgetCenter.shared.reloadAllTimelines()
                #endif
            } label: {
                HStack(spacing: 11) {
                    themeMiniSwatch(for: preset)

                    VStack(alignment: .leading, spacing: 3) {
                        FlowChipLayout(horizontalSpacing: 5, verticalSpacing: 4) {
                            Text(preset.title)
                                .font(.subheadline.weight(.heavy))
                                .fontDesign(preset.isOmarchyQuattroStyle ? .monospaced : .default)
                                .foregroundStyle(theme.primaryInk)

                            if preset.isOmarchyQuattroStyle {
                                OmarchyWordmarkBadge(
                                    text: "OMARCHY",
                                    fontSize: 7.5,
                                    gradientColors: [theme.accentPrimary, theme.accentSecondary],
                                    isDark: theme.isDark
                                )
                                .padding(.horizontal, 5.5)
                                .padding(.vertical, 2.5)
                                .background(
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(theme.accentPrimary.opacity(0.14))
                                )
                            }

                            if hasCustomColors {
                                Text("CUSTOMIZED")
                                    .themeFont(.microTag, in: theme)
                                    .foregroundStyle(theme.onAccentSecondary)
                                    .padding(.horizontal, 5.5)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(theme.accentSecondary))
                            }
                        }

                        Text(preset.subtitle)
                            .themeFont(.caption, in: theme)
                            .foregroundStyle(theme.secondaryInk)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 2)
                }
            }
            .buttonStyle(.plain)

            VStack(spacing: 6) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.headline)
                    .foregroundStyle(selected ? theme.accentPrimary : theme.secondaryInk)
                    .onTapGesture {
                        HapticsEngine.shared.playMechanicalTap()
                        prefs.selectThemePreset(preset)
                    }

                Button {
                    HapticsEngine.shared.playMechanicalTap()
                    customizingPreset = preset
                } label: {
                    Image(systemName: "paintpalette")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(theme.primaryInk)
                        .frame(width: 34, height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(theme.cardSurface)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(theme.borderInk, lineWidth: 0.9)
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Customize \(preset.title)")
            }
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: itemRadius, style: .continuous)
                .fill(selected ? theme.accentPrimary.opacity(0.12) : theme.canvasSecondary)
        )
        .overlay {
            if selected {
                RoundedRectangle(cornerRadius: itemRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: theme.focusGradientColors,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
            }
        }
    }

    private func themeMiniSwatch(for preset: ThemePreset) -> some View {
        let previewScheme: ColorScheme = (preset.signatureIsDark ?? false) ? .dark : .light
        let sample = ADHOUSEDThemeTokens.resolve(preset: preset, colorScheme: previewScheme)

        return ZStack {
            if preset.isOmarchyQuattroStyle {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(sample.canvasBackground)
                    .frame(width: 48, height: 48)
                    .overlay(
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 3) {
                                Circle().fill(sample.dueNowColor).frame(width: 4.5, height: 4.5)
                                Circle().fill(sample.warmingColor).frame(width: 4.5, height: 4.5)
                                Circle().fill(sample.freshColor).frame(width: 4.5, height: 4.5)
                                Spacer()
                            }
                            OmarchyPrismEmblemView(
                                primary: sample.accentPrimary,
                                secondary: sample.accentSecondary,
                                height: 11.5
                            )
                            HStack(spacing: 3) {
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(sample.accentPrimary)
                                    .frame(width: 17, height: 4)
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(sample.accentSecondary)
                                    .frame(width: 11, height: 4)
                            }
                        }
                        .padding(6.5)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: sample.focusGradientColors,
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.5
                            )
                    )
            } else {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(sample.canvasBackground)
                    .frame(width: 48, height: 48)
                    .overlay(
                        VStack(spacing: 5) {
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(sample.cardSurface)
                                .frame(width: 34, height: 18)
                                .overlay(
                                    HStack(spacing: 3) {
                                        Circle().fill(sample.accentPrimary).frame(width: 7, height: 7)
                                        RoundedRectangle(cornerRadius: 2)
                                            .fill(sample.primaryInk.opacity(0.65))
                                            .frame(width: 15, height: 4)
                                    }
                                )
                            HStack(spacing: 4) {
                                Circle().fill(sample.freshColor).frame(width: 7, height: 7)
                                Circle().fill(sample.accentPrimary).frame(width: 7, height: 7)
                                Circle().fill(sample.dueNowColor).frame(width: 7, height: 7)
                            }
                        }
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(sample.borderInk, lineWidth: preset == .chunkyNeoBrutalistPop ? 2.0 : 1.0)
                    )
            }
        }
    }

    // MARK: - 4. Icon Pack Style & Home Screen App Icon

    private var iconFlavorAndAppIconSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(theme.hudTag("ICON PACKS & APP ICON"))
                .themeFont(.microTag, in: theme)
                .foregroundStyle(theme.secondaryInk)

            Text("Choose how chore icons render across your rooms. **Match Theme** automatically uses sleek Omarchy geometric vector glyphs on Omarchy themes, fine architectural lines on Quiet themes, and duotone glass medallions elsewhere.")
                .themeFont(.caption, in: theme)
                .foregroundStyle(theme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 8) {
                ForEach(IconStylePreference.allCases) { stylePref in
                    let active = prefs.iconStylePreference == stylePref
                    Button {
                        HapticsEngine.shared.playMechanicalTap()
                        prefs.iconStylePreference = stylePref
                    } label: {
                        HStack(spacing: 12) {
                            ChoreIconBadgeView(
                                iconSymbol: "dishwasher.fill",
                                tint: theme.accentPrimary,
                                size: 36,
                                styleOverride: stylePref == .autoTheme ? nil : stylePref
                            )

                            VStack(alignment: .leading, spacing: 2) {
                                Text(stylePref.title)
                                    .themeFont(.subheadlineStrong, in: theme)
                                    .foregroundStyle(theme.primaryInk)
                                Text(stylePref.subtitle)
                                    .themeFont(.caption, in: theme)
                                    .foregroundStyle(theme.secondaryInk)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            Spacer()

                            Image(systemName: active ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(active ? theme.accentPrimary : theme.secondaryInk)
                        }
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 7 : 11, style: .continuous)
                                .fill(active ? theme.accentPrimary.opacity(0.14) : theme.canvasSecondary)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            #if canImport(UIKit)
            if UIApplication.shared.supportsAlternateIcons {
                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Home Screen App Icon")
                        .themeFont(.captionStrong, in: theme)
                        .foregroundStyle(theme.primaryInk)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(appIconChoices) { option in
                                let isChosen = currentAlternateIconName == option.iconName
                                Button {
                                    HapticsEngine.shared.playMechanicalTap()
                                    UIApplication.shared.setAlternateIconName(option.iconName) { error in
                                        if error == nil {
                                            Task { @MainActor in
                                                currentAlternateIconName = option.iconName
                                            }
                                        }
                                    }
                                } label: {
                                    VStack(spacing: 6) {
                                        appIconMiniPreview(for: option, isChosen: isChosen)

                                        Text(option.label)
                                            .themeFont(.captionStrong, in: theme)
                                            .foregroundStyle(isChosen ? theme.accentPrimary : theme.secondaryInk)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            #endif
        }
        .padding(15)
        .adhousedCard()
    }

    private func appIconMiniPreview(for option: AppIconChoiceItem, isChosen: Bool) -> some View {
        let borderGrad = LinearGradient(
            colors: option.borderColors.map { Color(hex: $0) },
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        return ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(hex: option.previewBg))
                .frame(width: 60, height: 60)

            VStack(spacing: 4) {
                // Mini top status dots + roof chevron
                Image(systemName: "chevron.up")
                    .font(.system(size: 15, weight: .black))
                    .foregroundStyle(borderGrad)

                // Mini Omarchy ● ❯ ◆ tri-emblem row
                HStack(spacing: 4) {
                    Circle()
                        .fill(Color(hex: option.bandColors[0]))
                        .frame(width: 11, height: 11)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .black))
                        .foregroundStyle(Color(hex: option.bandColors[1]))
                    Rectangle()
                        .fill(Color(hex: option.bandColors[2]))
                        .frame(width: 8.5, height: 8.5)
                        .rotationEffect(.degrees(45))
                }

                // Mini 4-bar freshness battery strip
                HStack(spacing: 2) {
                    ForEach(0..<4, id: \.self) { idx in
                        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                            .fill(Color(hex: option.bandColors[min(idx, option.bandColors.count - 1)]))
                            .frame(width: 8, height: 3)
                    }
                }
            }

            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    isChosen ? AnyShapeStyle(theme.accentPrimary) : AnyShapeStyle(borderGrad),
                    lineWidth: isChosen ? 2.8 : 1.8
                )
                .frame(width: 60, height: 60)
        }
    }

    // MARK: - 5. Vacation & Break Mode

    private var vacationAndBreakSection: some View {
        let activeBreak = prefs.activeVacationBreak()
        let upcomingBreak = prefs.nextUpcomingVacationBreak()

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(theme.hudTag("VACATION & BREAK MODE"))
                    .themeFont(.microTag, in: theme)
                    .foregroundStyle(theme.warmingColor)
                Spacer()
                if activeBreak != nil {
                    Text("ACTIVE")
                        .themeFont(.microTag, in: theme)
                        .foregroundStyle(theme.onWarming)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(theme.warmingColor))
                }
            }

            if let brk = activeBreak {
                Text("**\(brk.title)** is active (\(brk.formattedRangeSummary())). All chores and reminders are paused.")
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.primaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let upcoming = upcomingBreak {
                Text("Scheduled **\(upcoming.title)**: \(upcoming.formattedRangeSummary())")
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.primaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Going away for the weekend or on vacation? Set a start & end date and time to pause all chores and notifications.")
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 10) {
                Button {
                    HapticsEngine.shared.playMechanicalTap()
                    showingVacationBreakSheet = true
                } label: {
                    Label(
                        activeBreak != nil ? "Edit Break Dates" : "Set Vacation / Break Dates…",
                        systemImage: "calendar.badge.clock"
                    )
                    .themeFont(.subheadlineStrong, in: theme)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                }
                .buttonStyle(
                    TactileActionButtonStyle(
                        fill: theme.warmingColor,
                        foreground: theme.onWarming
                    )
                )

                if activeBreak != nil {
                    Button {
                        HapticsEngine.shared.playMechanicalTap()
                        try? TaskActionService.clearAwayPause(in: modelContext)
                    } label: {
                        Text("I'm Back")
                            .themeFont(.subheadlineStrong, in: theme)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                    }
                    .buttonStyle(TactileActionButtonStyle(fill: theme.freshColor, foreground: theme.onFresh))
                }
            }
        }
        .padding(15)
        .adhousedCard(highlightTint: activeBreak != nil ? theme.warmingColor : nil)
    }

    // MARK: - 5B. Weekly "When Able" Summary Ping

    private var openChoresDigestSection: some View {
        let enabledBinding = Binding<Bool>(
            get: { prefs.openChoresDigestConfig.isEnabled },
            set: { newValue in
                var copy = prefs.openChoresDigestConfig
                copy.isEnabled = newValue
                prefs.openChoresDigestConfig = copy
                session.refreshWidgetsAndReminders(in: modelContext)
                HouseholdCloudSyncService.shared.pushChangesIfConnected(in: modelContext)
            }
        )
        let hourBinding = Binding<Int>(
            get: { prefs.openChoresDigestConfig.hour },
            set: { newHour in
                var copy = prefs.openChoresDigestConfig
                copy.hour = newHour
                prefs.openChoresDigestConfig = copy
                session.refreshWidgetsAndReminders(in: modelContext)
                HouseholdCloudSyncService.shared.pushChangesIfConnected(in: modelContext)
            }
        )
        let symbols = Calendar.current.shortWeekdaySymbols
        let activeDays = Set(prefs.openChoresDigestConfig.weekdays)

        return VStack(alignment: .leading, spacing: 12) {
            Text(theme.hudTag("WHEN ABLE · WEEKLY SUMMARY PING"))
                .themeFont(.microTag, in: theme)
                .foregroundStyle(theme.accentSecondary)

            Toggle(isOn: enabledBinding) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("'X Chores Open This Week' Summary Ping")
                        .themeFont(.subheadlineStrong, in: theme)
                        .foregroundStyle(theme.primaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("A calm check-in for 'When Able' tasks — never nags per chore. Turn off for a completely silent open pool.")
                        .themeFont(.caption, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(theme.accentSecondary)

            if prefs.openChoresDigestConfig.isEnabled {
                Text("Summary ping days (\(prefs.openChoresDigestConfig.summaryText)):")
                    .themeFont(.captionStrong, in: theme)
                    .foregroundStyle(theme.primaryInk)

                HStack(spacing: 6) {
                    ForEach(1...7, id: \.self) { day in
                        let isSelected = activeDays.contains(day)
                        Button {
                            HapticsEngine.shared.playMechanicalTap()
                            var nextDays = activeDays
                            if isSelected && nextDays.count > 1 {
                                nextDays.remove(day)
                            } else {
                                nextDays.insert(day)
                            }
                            var copy = prefs.openChoresDigestConfig
                            copy.weekdays = nextDays.sorted()
                            prefs.openChoresDigestConfig = copy
                            session.refreshWidgetsAndReminders(in: modelContext)
                            HouseholdCloudSyncService.shared.pushChangesIfConnected(in: modelContext)
                        } label: {
                            Text(String(symbols[day - 1].prefix(2)))
                                .themeFont(.captionStrong, in: theme)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8.5)
                                .background(
                                    RoundedRectangle(cornerRadius: theme.isTerminalHUD ? 6 : 9, style: .continuous)
                                        .fill(isSelected ? theme.accentSecondary : theme.canvasSecondary)
                                )
                                .foregroundStyle(isSelected ? theme.onAccentSecondary : theme.primaryInk)
                        }
                        .buttonStyle(.plain)
                    }
                }

                Stepper("Ping Time: **\(hourBinding.wrappedValue):00**", value: hourBinding, in: 8...22)
                    .themeFont(.body, in: theme)
            }
        }
        .padding(15)
        .adhousedCard()
    }

    // MARK: - 6. Daytime Reminder Hours & Test Alert

    private var daytimeReminderWindowSection: some View {
        let household = households.first
        let startHourBinding = Binding<Int>(
            get: { (household?.awakeStartMinutes ?? 510) / 60 },
            set: { newHour in
                household?.awakeStartMinutes = newHour * 60
                try? modelContext.save()
                session.refreshWidgetsAndReminders(in: modelContext)
            }
        )
        let endHourBinding = Binding<Int>(
            get: { (household?.awakeEndMinutes ?? 1290) / 60 },
            set: { newHour in
                household?.awakeEndMinutes = newHour * 60
                try? modelContext.save()
                session.refreshWidgetsAndReminders(in: modelContext)
            }
        )

        return VStack(alignment: .leading, spacing: 12) {
            Text(theme.hudTag("DAYTIME REMINDER HOURS"))
                .themeFont(.microTag, in: theme)
                .foregroundStyle(theme.secondaryInk)

            Text("Reminders only alert you during your daytime hours — never overnight.")
                .themeFont(.caption, in: theme)
                .foregroundStyle(theme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)

            Stepper("Start Reminders At: **\(startHourBinding.wrappedValue):00**", value: startHourBinding, in: 5...12)
                .themeFont(.body, in: theme)
            Stepper("Quiet Overnight After: **\(endHourBinding.wrappedValue):00**", value: endHourBinding, in: 18...23)
                .themeFont(.body, in: theme)

            HStack(spacing: 8) {
                Label("\(NagBudgetScheduler.shared.scheduledSlotCount) reminders scheduled", systemImage: "bell.fill")
                Spacer()
                Label("\(ReminderCoordinator.shared.activeLiveActivityCount) pinned on Lock Screen", systemImage: "platter.filled.top.iphone")
            }
            .themeFont(.captionStrong, in: theme)
            .foregroundStyle(theme.accentPrimary)

            Button {
                Task {
                    _ = await NagBudgetScheduler.shared.requestNotificationAuthorization()
                    if let sample = tasks.first(where: { !$0.isArchived }) {
                        await NagBudgetScheduler.shared.scheduleTestPing(for: sample)
                        statusBannerMessage = "Test notification scheduled — lock your screen for 3 seconds to try 1-tap Mark Done!"
                    }
                }
            } label: {
                HStack {
                    Image(systemName: "bell.badge.fill")
                    Text("Send 3-Second Test Notification")
                }
                .themeFont(.subheadlineStrong, in: theme)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
            }
            .buttonStyle(TactileActionButtonStyle(fill: theme.dueNowColor, foreground: theme.onDueNow))
        }
        .padding(15)
        .adhousedCard()
    }
}
