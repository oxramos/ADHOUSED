import SwiftUI
import WidgetKit
import ActivityKit
import AppIntents
import ADHOUSEDCore
#if canImport(AlarmKit)
import AlarmKit
#endif

private func resolveLiveActivityTheme(presetRaw: String) -> ADHOUSEDThemeTokens {
    ADHOUSEDFontRegistry.registerFontsIfNeeded()
    let prefs = ADHOUSEDPreferences.shared
    prefs.reloadFromSharedDefaults()
    let preset = ThemePreset(rawValue: presetRaw) ?? prefs.themePreset
    let scheme = ADHOUSEDThemeTokens.effectiveColorScheme(
        preset: preset,
        preference: prefs.colorSchemePreference,
        systemColorScheme: .dark
    )
    return ADHOUSEDThemeTokens.resolve(
        preset: preset,
        colorScheme: scheme,
        overrides: prefs.colorOverrides(for: preset)
    )
}

// MARK: - 1. Sticky Lock Screen Persistent Reminder Live Activity

struct ChoreNagLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ChoreNagActivityAttributes.self) { context in
            let theme = resolveLiveActivityTheme(presetRaw: context.state.themePresetRaw)
            let safeSym = ChoreIconCatalog.fallbackSystemSymbol(for: context.attributes.iconSymbol)

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: safeSym)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(theme.dueNowColor)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text(theme.hudTag(context.attributes.roomTitle.uppercased()))
                                .font(.system(size: 10, weight: .black, design: theme.fontDesign))
                                .foregroundStyle(theme.dueNowColor)
                            if let emoji = context.state.responsibleMemberEmoji,
                               let name = context.state.responsibleMemberName {
                                Text("· \(emoji) \(name)'s Turn")
                                    .font(.system(size: 10, weight: .bold, design: theme.fontDesign))
                                    .foregroundStyle(theme.secondaryInk)
                            }
                        }
                        Text(context.attributes.taskTitle)
                            .themeFont(.cardTitle, in: theme)
                            .foregroundStyle(theme.primaryInk)
                            .lineLimit(2)
                    }

                    Spacer()

                    Text("~\(context.attributes.estimatedMinutes)m")
                        .themeFont(.chip, in: theme)
                        .foregroundStyle(theme.primaryInk)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: theme.pillCornerRadius, style: .continuous)
                                .fill(theme.cardSurface)
                        )
                }

                HStack(spacing: 8) {
                    Button(intent: CompleteTaskIntent(taskIDString: context.attributes.taskIDString, fromWidgetUndoable: false)) {
                        HStack(spacing: 5) {
                            Image(systemName: "checkmark.circle.fill")
                            Text("Mark Done")
                        }
                        .themeFont(.bodyStrong, in: theme)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(RoundedRectangle(cornerRadius: theme.pillCornerRadius, style: .continuous).fill(theme.accentPrimary))
                        .foregroundStyle(theme.onAccentPrimary)
                    }
                    .buttonStyle(.plain)

                    Button(intent: PauseTaskRemindersIntent(taskIDString: context.attributes.taskIDString, pauseMinutes: 60)) {
                        HStack(spacing: 4) {
                            Image(systemName: "pause.fill")
                            Text(context.state.isPaused ? "Paused" : "Pause 1h")
                        }
                        .themeFont(.chip, in: theme)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 9)
                        .background(RoundedRectangle(cornerRadius: theme.pillCornerRadius, style: .continuous).fill(theme.cardSurface))
                        .foregroundStyle(theme.primaryInk)
                    }
                    .buttonStyle(.plain)

                    Button(intent: PauseTaskRemindersIntent(taskIDString: "", pauseMinutes: 180)) {
                        Text("Away 3h")
                            .themeFont(.chip, in: theme)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 9)
                            .background(RoundedRectangle(cornerRadius: theme.pillCornerRadius, style: .continuous).fill(theme.cardSurface))
                            .foregroundStyle(theme.secondaryInk)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(14)
            .fontDesign(theme.fontDesign)
            .activityBackgroundTint(theme.canvasBackground)
            .activitySystemActionForegroundColor(theme.primaryInk)

        } dynamicIsland: { context in
            let theme = resolveLiveActivityTheme(presetRaw: context.state.themePresetRaw)
            let safeSym = ChoreIconCatalog.fallbackSystemSymbol(for: context.attributes.iconSymbol)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: safeSym)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(theme.dueNowColor)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(ChoreTask.humanIntervalText(forMinutes: context.state.nagIntervalMinutes))
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(theme.dueNowColor)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.taskTitle)
                        .font(.subheadline.weight(.heavy))
                        .lineLimit(2)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 10) {
                        Button(intent: CompleteTaskIntent(taskIDString: context.attributes.taskIDString, fromWidgetUndoable: false)) {
                            Label("Done", systemImage: "checkmark.circle.fill")
                                .font(.caption.weight(.heavy))
                                .frame(maxWidth: .infinity)
                        }
                        Button(intent: PauseTaskRemindersIntent(taskIDString: context.attributes.taskIDString, pauseMinutes: 60)) {
                            Label("Pause 1h", systemImage: "pause.circle")
                                .font(.caption.weight(.bold))
                        }
                    }
                }
            } compactLeading: {
                Image(systemName: safeSym)
                    .foregroundStyle(theme.dueNowColor)
            } compactTrailing: {
                Text("~\(context.attributes.estimatedMinutes)m")
                    .font(.caption2.weight(.black))
                    .foregroundStyle(theme.dueNowColor)
            } minimal: {
                Image(systemName: safeSym)
                    .foregroundStyle(theme.dueNowColor)
            }
        }
    }
}

// MARK: - 2. Focus Timer Countdown Live Activity

struct SprintTimerLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: SprintTimerActivityAttributes.self) { context in
            let theme = resolveLiveActivityTheme(presetRaw: context.state.themePresetRaw)

            HStack(spacing: 14) {
                Image(systemName: "timer")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(theme.warmingColor)

                VStack(alignment: .leading, spacing: 3) {
                    Text(theme.hudTag("FOCUS TIMER"))
                        .font(.system(size: 10, weight: .black, design: theme.fontDesign))
                        .foregroundStyle(theme.warmingColor)
                    Text(context.attributes.taskTitle)
                        .themeFont(.bodyStrong, in: theme)
                        .foregroundStyle(theme.primaryInk)
                        .lineLimit(2)
                    Text(timerInterval: context.state.startDate...context.state.targetEndDate, countsDown: true)
                        .font(.system(.title3, design: theme.fontDesign).weight(.black).monospacedDigit())
                        .foregroundStyle(theme.primaryInk)
                }

                Spacer()

                Button(intent: CompleteTaskIntent(taskIDString: context.attributes.taskIDString, fromWidgetUndoable: false)) {
                    VStack(spacing: 2) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.headline.weight(.bold))
                        Text("Done!")
                            .themeFont(.caption, in: theme)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: theme.pillCornerRadius, style: .continuous)
                            .fill(theme.freshColor)
                    )
                    .foregroundStyle(theme.onFresh)
                }
                .buttonStyle(.plain)
            }
            .padding(14)
            .fontDesign(theme.fontDesign)
            .activityBackgroundTint(theme.canvasBackground)
            .activitySystemActionForegroundColor(theme.primaryInk)

        } dynamicIsland: { context in
            let theme = resolveLiveActivityTheme(presetRaw: context.state.themePresetRaw)

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "timer")
                        .foregroundStyle(theme.warmingColor)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(timerInterval: context.state.startDate...context.state.targetEndDate, countsDown: true)
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(theme.warmingColor)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.taskTitle)
                        .font(.subheadline.weight(.heavy))
                        .lineLimit(2)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Button(intent: CompleteTaskIntent(taskIDString: context.attributes.taskIDString, fromWidgetUndoable: false)) {
                        Label("Finished — Mark Done!", systemImage: "checkmark.seal.fill")
                            .font(.caption.weight(.heavy))
                    }
                }
            } compactLeading: {
                Image(systemName: "timer")
                    .foregroundStyle(theme.warmingColor)
            } compactTrailing: {
                Text(timerInterval: context.state.startDate...context.state.targetEndDate, countsDown: true)
                    .font(.caption2.monospacedDigit())
                    .frame(width: 42)
                    .foregroundStyle(theme.warmingColor)
            } minimal: {
                Image(systemName: "timer")
                    .foregroundStyle(theme.warmingColor)
            }
        }
    }
}

// MARK: - 3. AlarmKit Evening Must-Do Alarm Live Activity Configuration

#if canImport(AlarmKit)
@available(iOS 26.1, *)
struct ChoreCutoffAlarmLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<ChoreAlarmMetadata>.self) { context in
            HStack(spacing: 12) {
                Image(systemName: "alarm.waves.left.and.right.fill")
                    .font(.title2)
                    .foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text("EVENING CHORE ALARM")
                        .font(.system(size: 10, weight: .black))
                        .foregroundStyle(.orange)
                    Text(context.attributes.metadata?.taskTitle ?? "Household Chore")
                        .font(.headline.weight(.heavy))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                }
                Spacer()
            }
            .padding(14)
            .activityBackgroundTint(Color(hex: "#1A1210"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.metadata?.taskTitle ?? "Evening Alarm")
                        .font(.subheadline.weight(.heavy))
                }
            } compactLeading: {
                Image(systemName: "alarm.fill")
                    .foregroundStyle(.orange)
            } compactTrailing: {
                Text("Alarm")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.orange)
            } minimal: {
                Image(systemName: "alarm.fill")
                    .foregroundStyle(.orange)
            }
        }
    }
}
#endif
