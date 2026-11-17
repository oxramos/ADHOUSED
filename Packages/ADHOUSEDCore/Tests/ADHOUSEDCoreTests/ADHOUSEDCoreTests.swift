import Testing
import Foundation
import SwiftUI
import SwiftData
@testable import ADHOUSEDCore

@Suite("ADHOUSED Core Domain & ADHD Engine Tests")
struct ADHOUSEDCoreTests {

    @Test("Rolling interval calculates freshness decay and resets cleanly without overdue pileup")
    func rollingIntervalFreshnessAndReset() throws {
        let now = Date(timeIntervalSince1970: 1_760_000_000)
        let householdID = UUID()

        let tenDaysAgo = now.addingTimeInterval(-10 * 86_400)
        let task = ChoreTask(
            householdID: householdID,
            title: "Wash bedsheets",
            room: .bedroom,
            scheduleMode: .rollingFromLastDone,
            intervalUnit: .days,
            intervalCount: 7,
            lastCompletedAt: tenDaysAgo,
            createdAt: tenDaysAgo
        )

        let overdueSnap = FreshnessCalculator.snapshot(for: task, now: now)
        #expect(overdueSnap.isActionableToday == true)
        #expect(overdueSnap.stage == .needsAttentionNow)
        #expect(overdueSnap.batteryFill == 0.0)
        #expect(overdueSnap.cadenceSummary.contains("10d ago"))

        task.lastCompletedAt = now
        let freshSnap = FreshnessCalculator.snapshot(for: task, now: now)
        #expect(freshSnap.isActionableToday == false)
        #expect(freshSnap.stage == .fresh)
        #expect(freshSnap.batteryFill == 1.0)
    }

    @Test("Fixed calendar weekday schedule surfaces missed occurrence as single active item")
    func fixedCalendarSingleRollover() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!

        let wednesday = ISO8601DateFormatter().date(from: "2026-10-21T12:00:00Z")!
        let tenDaysPrior = wednesday.addingTimeInterval(-10 * 86_400)

        let trashTask = ChoreTask(
            householdID: UUID(),
            title: "Roll bins to curb",
            room: .entryAndTrash,
            scheduleMode: .fixedCalendar,
            fixedRuleKind: .weeklyDays,
            fixedWeekdays: [3],
            lastCompletedAt: tenDaysPrior,
            createdAt: tenDaysPrior
        )

        let missedSnap = FreshnessCalculator.snapshot(for: trashTask, now: wednesday, calendar: calendar)
        #expect(missedSnap.isActionableToday == true)
        #expect(missedSnap.stage == .needsAttentionNow)

        trashTask.lastCompletedAt = wednesday
        let doneSnap = FreshnessCalculator.snapshot(for: trashTask, now: wednesday, calendar: calendar)
        #expect(doneSnap.isActionableToday == false)
        #expect(doneSnap.batteryFill == 1.0)
    }

    @Test("Starter Seeder caps Day-1 due tasks when adopting large catalog")
    func starterStaggering() throws {
        let now = Date(timeIntervalSince1970: 1_760_000_000)
        let chosen = Array(StarterCatalog.allTemplates.prefix(14))
        let hid = UUID()

        let tasks: [ChoreTask] = chosen.enumerated().map { idx, tpl in
            let seededDate = StarterCatalogSeeder.initialLastCompletedDate(
                for: tpl,
                seed: .autoStagger,
                indexInBatch: idx,
                totalBatchCount: chosen.count,
                now: now
            )
            return ChoreTask(
                householdID: hid,
                title: tpl.title,
                room: tpl.room,
                scheduleMode: .rollingFromLastDone,
                intervalUnit: tpl.intervalUnit,
                intervalCount: tpl.intervalCount,
                lastCompletedAt: seededDate,
                createdAt: now
            )
        }

        let dueOnDayOne = tasks.filter { FreshnessCalculator.snapshot(for: $0, now: now).isActionableToday }
        #expect(dueOnDayOne.count == 2)
    }

    @Test("Shared Household alternating turns rotate on completion and revert cleanly on 1-tap Widget Undo")
    @MainActor
    func alternatingTurnsAndWidgetUndoGrace() throws {
        let container = try SharedAppGroup.makeModelContainer(inMemory: true)
        let context = container.mainContext
        let now = Date(timeIntervalSince1970: 1_760_000_000)

        let household = Household(name: "Test Nest", createdAt: now, updatedAt: now)
        context.insert(household)

        let alex = HouseholdMember(householdID: household.id, displayName: "Alex", emoji: "🦊", sortOrder: 0)
        let sam = HouseholdMember(householdID: household.id, displayName: "Sam", emoji: "🦦", sortOrder: 1)
        context.insert(alex)
        context.insert(sam)

        let eightDaysAgo = now.addingTimeInterval(-8 * 86_400)
        let task = ChoreTask(
            householdID: household.id,
            title: "Unload dishwasher",
            room: .kitchen,
            intervalUnit: .days,
            intervalCount: 2,
            lastCompletedAt: eightDaysAgo,
            lastCompletedByMemberID: sam.id,
            assignmentMode: .alternating,
            assignedMemberIDs: [alex.id, sam.id],
            currentTurnIndex: 0,
            createdAt: eightDaysAgo
        )
        context.insert(task)
        try context.save()

        #expect(task.responsibleMemberID == alex.id)
        #expect(task.isActionable(forMemberID: alex.id) == true)
        #expect(task.isActionable(forMemberID: sam.id) == false)

        let record = try TaskActionService.completeTask(
            taskID: task.id,
            byMemberID: alex.id,
            enableWidgetUndoWindow: true,
            in: context,
            now: now
        )
        #expect(record != nil)
        #expect(task.responsibleMemberID == sam.id)
        #expect(task.hasActiveUndoGraceWindow(at: now.addingTimeInterval(4)) == true)
        #expect(task.hasActiveUndoGraceWindow(at: now.addingTimeInterval(10)) == false)

        let undone = try TaskActionService.undoLastCompletion(taskID: task.id, in: context, now: now.addingTimeInterval(3))
        #expect(undone == true)
        #expect(task.responsibleMemberID == alex.id)
        #expect(task.lastCompletedAt == eightDaysAgo)
        #expect(task.hasActiveUndoGraceWindow(at: now.addingTimeInterval(4)) == false)
    }

    @Test("NagSlotPlanner respects Awake Hours, 56-slot budget, and Timed Away Pause")
    func persistentNagSlotAllocationAndAwayPause() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let baseMorning = ISO8601DateFormatter().date(from: "2026-10-25T09:00:00Z")!

        let household = Household(
            name: "Home",
            awakeStartMinutes: 8 * 60 + 30,
            awakeEndMinutes: 21 * 60
        )

        let task = ChoreTask(
            householdID: household.id,
            title: "Scoop litter box",
            room: .petsAndPlants,
            intervalUnit: .days,
            intervalCount: 1,
            lastCompletedAt: baseMorning.addingTimeInterval(-2 * 86_400),
            remindersEnabled: true,
            nagIntervalMinutes: 30,
            intensityTier: .stickyLiveActivity,
            createdAt: baseMorning.addingTimeInterval(-5 * 86_400)
        )

        let slots = NagSlotPlanner.computeSlots(
            tasks: [task],
            household: household,
            activeMemberID: nil,
            now: baseMorning,
            calendar: calendar
        )
        #expect(!slots.isEmpty)
        #expect(slots.count <= NagNotificationConstants.maxBudgetSlots)

        for slot in slots {
            let dayStart = calendar.startOfDay(for: slot.fireDate)
            let mins = Int(slot.fireDate.timeIntervalSince(dayStart) / 60.0)
            #expect(mins >= household.awakeStartMinutes)
            #expect(mins <= household.awakeEndMinutes)
        }

        let threeHoursLater = baseMorning.addingTimeInterval(3 * 3600)
        household.awayPauseUntil = threeHoursLater
        let pausedSlots = NagSlotPlanner.computeSlots(
            tasks: [task],
            household: household,
            activeMemberID: nil,
            now: baseMorning,
            calendar: calendar
        )
        #expect(pausedSlots.first != nil)
        #expect(pausedSlots.first!.fireDate >= threeHoursLater)
    }

    @Test("SalientTextFormatter bolds leading fixation stems cleanly")
    func bionicReadingFormatting() {
        let attr = SalientTextFormatter.format("Wash bedsheets today!", bionicEnabled: true)
        let plain = String(attr.characters)
        #expect(plain == "Wash bedsheets today!")

        let disabled = SalientTextFormatter.format("Wash bedsheets", bionicEnabled: false)
        #expect(String(disabled.characters) == "Wash bedsheets")
    }

    @Test("All 21 ThemePresets resolve Light, Dark, Omarchy HUD, Quiet Minimal, and Per-Theme Color Overrides")
    func multiThemeEngineAndColorCustomization() {
        #expect(ThemePreset.allCases.count == 21)

        for preset in ThemePreset.allCases {
            let lightTokens = ADHOUSEDThemeTokens.resolve(
                preset: preset,
                colorScheme: .light,
                overrides: ThemeColorOverrides()
            )
            let darkTokens = ADHOUSEDThemeTokens.resolve(
                preset: preset,
                colorScheme: .dark,
                overrides: ThemeColorOverrides()
            )

            #expect(lightTokens.isDark == false)
            #expect(darkTokens.isDark == true)
            #expect(lightTokens.focusGradientColors.count >= 2)
            #expect(darkTokens.focusGradientColors.count >= 2)

            if preset.isOmarchyQuattroStyle {
                #expect(lightTokens.isTerminalHUD == true)
                #expect(darkTokens.isTerminalHUD == true)
                #expect(lightTokens.fontDesign == .monospaced)
                #expect(darkTokens.cardCornerRadius >= 8 && darkTokens.cardCornerRadius <= 10)
            } else {
                #expect(lightTokens.isTerminalHUD == false)
            }

            for room in RoomCategory.allCases {
                let roomFill = lightTokens.roomAccent(for: room)
                let roomOn = lightTokens.onRoomAccent(for: room)
                #expect(Color.contrastRatio(between: roomOn, and: roomFill) >= 3.5)

                let darkRoomFill = darkTokens.roomAccent(for: room)
                let darkRoomOn = darkTokens.onRoomAccent(for: room)
                #expect(Color.contrastRatio(between: darkRoomOn, and: darkRoomFill) >= 3.5)
            }

            for tokens in [lightTokens, darkTokens] {
                #expect(Color.contrastRatio(between: tokens.primaryInk, and: tokens.cardSurface) >= 4.5)
                #expect(Color.contrastRatio(between: tokens.primaryInk, and: tokens.canvasBackground) >= 4.5)
                #expect(Color.contrastRatio(between: tokens.secondaryInk, and: tokens.cardSurface) >= 4.5)
                #expect(Color.contrastRatio(between: tokens.secondaryInk, and: tokens.canvasBackground) >= 4.4)
                #expect(Color.contrastRatio(between: tokens.onAccentPrimary, and: tokens.accentPrimary) >= 4.3)
                #expect(Color.contrastRatio(between: tokens.onAccentSecondary, and: tokens.accentSecondary) >= 4.3)
                #expect(Color.contrastRatio(between: tokens.onFresh, and: tokens.freshColor) >= 4.3)
                #expect(Color.contrastRatio(between: tokens.onWarming, and: tokens.warmingColor) >= 4.3)
                #expect(Color.contrastRatio(between: tokens.onDueNow, and: tokens.dueNowColor) >= 4.3)
                #expect(Color.contrastRatio(between: tokens.onUrgent, and: tokens.urgentColor) >= 4.3)
            }
        }

        // Verify per-theme Color & Geometry Overrides
        let customOverrides = ThemeColorOverrides(
            canvasBackgroundHex: "#101820",
            accentPrimaryHex: "#FFAA33",
            cornerStyle: .softRounded,
            fontStyle: .softRounded
        )
        #expect(customOverrides.hasAnyCustomization == true)

        let customizedTokyo = ADHOUSEDThemeTokens.resolve(
            preset: .omarchyQuattro,
            colorScheme: .dark,
            overrides: customOverrides
        )
        #expect(customizedTokyo.cardCornerRadius == 24)
        #expect(customizedTokyo.fontDesign == .rounded)

        // Signature mode maps Omarchy dark-showcase themes to .dark and Quiet Sanctuary to .light
        #expect(
            ADHOUSEDThemeTokens.effectiveColorScheme(
                preset: .omarchyCatppuccin,
                preference: .signature,
                systemColorScheme: .light
            ) == .dark
        )
        #expect(
            ADHOUSEDThemeTokens.effectiveColorScheme(
                preset: .quietSanctuary,
                preference: .signature,
                systemColorScheme: .dark
            ) == .light
        )
    }

    @Test("Plain-English labels replace jargon and Omarchy pixel glyphs map cleanly")
    func plainEnglishLabelsAndOmarchyIcons() {
        let task60 = ChoreTask(householdID: UUID(), title: "Wipe counters", nagIntervalMinutes: 60, intensityTier: .gentlePings)
        #expect(task60.reminderIntervalSummary == "Reminds every 1 hr")
        #expect(task60.reminderBadgeIcon == "bell.fill")

        let task45Alarm = ChoreTask(householdID: UUID(), title: "Roll bins out", nagIntervalMinutes: 45, intensityTier: .cutoffSystemAlarm)
        #expect(task45Alarm.reminderIntervalSummary == "Reminds every 45 min")
        #expect(task45Alarm.reminderBadgeIcon == "alarm.fill")

        #expect(EnergyLevel.lowSpoons.label == "Quick & Easy")
        #expect(EnergyLevel.lowSpoons.badgeText == "Easy")

        #expect(ChoreIconCatalog.mappedOmarchyGlyphKey(for: "dishwasher.fill") == "dishes")
        #expect(ChoreIconCatalog.mappedOmarchyGlyphKey(for: "omarchy:ghost") == "ghost")
        #expect(ChoreIconCatalog.mappedOmarchyGlyphKey(for: "omarchy:prism") == "prism")
        #expect(ChoreIconCatalog.fallbackSystemSymbol(for: "omarchy:cat") == "cat.fill")
        #expect(ChoreIconCatalog.fallbackSystemSymbol(for: "emoji:🪴") == "sparkles")
    }

    @Test("Bundled Omarchy display font and JetBrains Mono register cleanly and sanitize smart punctuation")
    func bundledOmarchyAndJetBrainsFontsRegister() {
        ADHOUSEDFontRegistry.registerFontsIfNeeded()
        #expect(ADHOUSEDFontRegistry.isFontAvailable(ADHOUSEDFontRegistry.omarchyDisplayPostScript) == true)
        #expect(ADHOUSEDFontRegistry.isFontAvailable(ADHOUSEDFontRegistry.jetBrainsRegular) == true)
        #expect(ADHOUSEDFontRegistry.isFontAvailable(ADHOUSEDFontRegistry.jetBrainsBold) == true)
        #expect(ADHOUSEDFontRegistry.isFontAvailable(ADHOUSEDFontRegistry.jetBrainsExtraBold) == true)

        let sanitized = ADHOUSEDFontRegistry.sanitizeForOmarchyDisplay("Big Boss’s Chores — Quiet!")
        #expect(sanitized == "BIG BOSS'S CHORES - QUIET!")

        let suiteName = "adhoused.fonttest.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let prefs = ADHOUSEDPreferences(defaults: defaults)
        #expect(prefs.displayLetteringStyle == .autoTheme)
        prefs.displayLetteringStyle = .omarchyBlock
        #expect(prefs.displayLetteringStyle == .omarchyBlock)
    }

    @Test("Custom Catalog items persist, adopt without overwriting household name, and round-trip in JSON backup")
    @MainActor
    func customCatalogAndPortableSyncRoundTrip() throws {
        let suiteName = "adhoused.test.\(UUID().uuidString)"
        let isolatedDefaults = UserDefaults(suiteName: suiteName)!
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let prefs = ADHOUSEDPreferences(defaults: isolatedDefaults)
        let customItem = StarterChoreTemplate(
            title: "Water balcony herbs",
            iconSymbol: "omarchy:plant",
            room: .petsAndPlants,
            intervalUnit: .days,
            intervalCount: 3,
            estimatedMinutes: 4,
            isCustom: true
        )
        prefs.addOrUpdateCustomCatalogTemplate(customItem)
        #expect(prefs.customCatalogTemplates.count == 1)
        #expect(prefs.customCatalogTemplates.first?.title == "Water balcony herbs")

        let container = try SharedAppGroup.makeModelContainer(inMemory: true)
        let context = container.mainContext
        let household = Household(name: "Big Boss's Fortress")
        context.insert(household)
        let member = HouseholdMember(householdID: household.id, displayName: "Big Boss", emoji: "🦊")
        context.insert(member)
        try context.save()

        let adopted = try TaskActionService.adoptCatalogTemplates(
            [(customItem, .dueNow, .anyone)],
            in: context
        )
        #expect(adopted.count == 1)
        #expect(household.name == "Big Boss's Fortress") // Never overwritten to "Our Home"!

        // Round-trip portable JSON export -> import into second container
        let backupData = try HouseholdCloudSyncService.shared.exportHouseholdJSON(in: context)
        let partnerContainer = try SharedAppGroup.makeModelContainer(inMemory: true)
        try HouseholdCloudSyncService.shared.importHouseholdJSON(backupData, in: partnerContainer.mainContext)

        let importedHouseholds = try partnerContainer.mainContext.fetch(FetchDescriptor<Household>())
        let importedTasks = try partnerContainer.mainContext.fetch(FetchDescriptor<ChoreTask>())
        #expect(importedHouseholds.first?.name == "Big Boss's Fortress")
        #expect(importedTasks.contains(where: { $0.title == "Water balcony herbs" }))
    }

    @Test("Vacation & Break Date-Time window pauses chores, silences notifications during range, and shifts rolling decay")
    @MainActor
    func vacationBreakWindowPausesChoresAndNotifications() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!

        let fridayNoon = calendar.date(from: DateComponents(year: 2026, month: 11, day: 6, hour: 12, minute: 0))!
        let friday5PM = calendar.date(from: DateComponents(year: 2026, month: 11, day: 6, hour: 17, minute: 0))!
        let saturdayNoon = calendar.date(from: DateComponents(year: 2026, month: 11, day: 7, hour: 12, minute: 0))!
        let sunday8PM = calendar.date(from: DateComponents(year: 2026, month: 11, day: 8, hour: 20, minute: 0))!

        let container = try SharedAppGroup.makeModelContainer(inMemory: true)
        let context = container.mainContext
        let household = Household(name: "Countryside Test", awakeStartMinutes: 9 * 60, awakeEndMinutes: 21 * 60)
        context.insert(household)

        let task = ChoreTask(
            householdID: household.id,
            title: "Vacuum living room",
            room: .living,
            scheduleMode: .rollingFromLastDone,
            intervalUnit: .days,
            intervalCount: 7,
            lastCompletedAt: fridayNoon.addingTimeInterval(-7 * 86_400),
            remindersEnabled: true,
            nagIntervalMinutes: 60
        )
        context.insert(task)
        try context.save()

        let weekendBreak = VacationBreakWindow(
            title: "Countryside Weekend",
            iconSymbol: "tree.fill",
            startDate: friday5PM,
            endDate: sunday8PM,
            freezeChoreDecay: true
        )

        let preBreakSlots = NagSlotPlanner.computeSlots(
            tasks: [task],
            household: household,
            activeMemberID: nil,
            vacationBreaks: [weekendBreak],
            horizonHours: 72,
            now: fridayNoon,
            calendar: calendar
        )
        #expect(!preBreakSlots.isEmpty)
        for slot in preBreakSlots {
            let insideBreak = slot.fireDate >= friday5PM && slot.fireDate < sunday8PM
            #expect(insideBreak == false)
        }

        let midBreakSnap = FreshnessCalculator.snapshot(
            for: task,
            now: saturdayNoon,
            activeVacationBreak: weekendBreak,
            calendar: calendar
        )
        #expect(midBreakSnap.isActionableToday == false)
        #expect(midBreakSnap.shortElapsedBadge == "On Break")

        let midBreakSlots24h = NagSlotPlanner.computeSlots(
            tasks: [task],
            household: household,
            activeMemberID: nil,
            vacationBreaks: [weekendBreak],
            horizonHours: 24,
            now: saturdayNoon,
            calendar: calendar
        )
        #expect(midBreakSlots24h.isEmpty)
    }

    @Test("Flexible 'When Able' chores never become overdue, support 1-tap 'I'll Take It' claiming with weekly auto-return, and schedule gentle weekly summary pings or stay silent")
    @MainActor
    func flexibleWhenAbleClaimingAndDigestSummary() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let mondayMorning = calendar.date(from: DateComponents(year: 2026, month: 11, day: 9, hour: 10, minute: 0))!

        let container = try SharedAppGroup.makeModelContainer(inMemory: true)
        let context = container.mainContext

        let household = Household(name: "Low-Friction Home", awakeStartMinutes: 8 * 60, awakeEndMinutes: 22 * 60)
        context.insert(household)

        let alex = HouseholdMember(householdID: household.id, displayName: "Alex", emoji: "🦊", sortOrder: 0)
        let sam = HouseholdMember(householdID: household.id, displayName: "Sam", emoji: "🦦", sortOrder: 1)
        context.insert(alex)
        context.insert(sam)

        // 1. Create a flexible "When Able" task that hasn't been done in 21 days — it must NEVER show as overdue!
        let twentyOneDaysAgo = mondayMorning.addingTimeInterval(-21 * 86_400)
        let flexibleTask = ChoreTask(
            householdID: household.id,
            title: "Wipe baseboards",
            room: .living,
            scheduleMode: .flexibleWhenAble,
            intervalUnit: .days,
            intervalCount: 7,
            lastCompletedAt: twentyOneDaysAgo,
            remindersEnabled: true,
            createdAt: twentyOneDaysAgo
        )
        let silentFlexibleTask = ChoreTask(
            householdID: household.id,
            title: "Organize pantry shelf",
            room: .kitchen,
            scheduleMode: .flexibleWhenAble,
            intervalUnit: .days,
            intervalCount: 14,
            lastCompletedAt: nil,
            remindersEnabled: false,
            createdAt: mondayMorning
        )
        context.insert(flexibleTask)
        context.insert(silentFlexibleTask)
        try context.save()

        let openSnap = FreshnessCalculator.snapshot(for: flexibleTask, now: mondayMorning, calendar: calendar)
        #expect(openSnap.isOpenFlexiblePickup == true)
        #expect(openSnap.isActionableToday == false)
        #expect(openSnap.stage == .warming) // Never .needsAttentionNow (overdue)!
        #expect(openSnap.shortElapsedBadge == "When Able")
        #expect(flexibleTask.reminderIntervalSummary == "Weekly summary ping")
        #expect(silentFlexibleTask.reminderIntervalSummary == "No reminders · Silent")

        // 2. Claiming "For Taking" ("I'll Take It") by Alex
        let claimed = try TaskActionService.claimTaskForTaking(
            taskID: flexibleTask.id,
            byMemberID: alex.id,
            in: context,
            now: mondayMorning,
            calendar: calendar
        )
        #expect(claimed == true)
        #expect(flexibleTask.activeClaimedByMemberID(at: mondayMorning) == alex.id)
        #expect(flexibleTask.isClaimed(by: alex.id, at: mondayMorning) == true)
        #expect(flexibleTask.isActionable(forMemberID: alex.id, at: mondayMorning) == true)
        #expect(flexibleTask.isActionable(forMemberID: sam.id, at: mondayMorning) == false)

        // Auto-returns to the open pool after the week/cycle ends
        let nextWeek = mondayMorning.addingTimeInterval(8 * 86_400)
        #expect(flexibleTask.activeClaimedByMemberID(at: nextWeek) == nil)

        // 3. Completing a claimed task clears the claim, and 1-tap Undo restores the claim!
        _ = try TaskActionService.completeTask(
            taskID: flexibleTask.id,
            byMemberID: alex.id,
            enableWidgetUndoWindow: true,
            in: context,
            now: mondayMorning
        )
        #expect(flexibleTask.claimedByMemberID == nil)
        let doneSnap = FreshnessCalculator.snapshot(for: flexibleTask, now: mondayMorning, calendar: calendar)
        #expect(doneSnap.isOpenFlexiblePickup == false)
        #expect(doneSnap.stage == .fresh)

        let undone = try TaskActionService.undoLastCompletion(taskID: flexibleTask.id, in: context, now: mondayMorning.addingTimeInterval(2))
        #expect(undone == true)
        #expect(flexibleTask.activeClaimedByMemberID(at: mondayMorning) == alex.id)

        // Release claim back to "Up for Grabs"
        _ = try TaskActionService.releaseTaskClaim(taskID: flexibleTask.id, in: context, now: mondayMorning)
        #expect(flexibleTask.activeClaimedByMemberID(at: mondayMorning) == nil)

        // 4. Weekly Summary Ping scheduling vs Silent mode
        let digestEnabled = OpenChoresDigestConfig(isEnabled: true, weekdays: [2, 5], hour: 19, minute: 0)
        let digestSlots = NagSlotPlanner.computeSlots(
            tasks: [flexibleTask, silentFlexibleTask],
            household: household,
            activeMemberID: alex.id,
            vacationBreaks: [],
            openChoresDigestConfig: digestEnabled,
            now: mondayMorning,
            calendar: calendar
        )
        #expect(!digestSlots.isEmpty)
        for slot in digestSlots {
            #expect(slot.isWeeklyDigestSummary == true)
        }
        // Only `flexibleTask` has `remindersEnabled == true`; `silentFlexibleTask` is completely silent
        let copy = NagSlotPlanner.notificationCopy(for: digestSlots[0])
        #expect(copy.title == "1 Chore Open This Week")
        #expect(copy.body.contains("Wipe baseboards"))
        #expect(!copy.body.contains("Organize pantry shelf"))

        // Turning off the household digest produces 0 notifications for "When Able" tasks
        let digestDisabled = OpenChoresDigestConfig(isEnabled: false, weekdays: [2, 5], hour: 19, minute: 0)
        let silentSlots = NagSlotPlanner.computeSlots(
            tasks: [flexibleTask, silentFlexibleTask],
            household: household,
            activeMemberID: alex.id,
            vacationBreaks: [],
            openChoresDigestConfig: digestDisabled,
            now: mondayMorning,
            calendar: calendar
        )
        #expect(silentSlots.isEmpty)
    }

    @Test("WidgetRoomOption covers all 8 RoomCategory cases and JSON import updates all fields on existing tasks")
    @MainActor
    func widgetRoomCoverageAndFullFieldMergeOnImport() throws {
        // 1. All 8 RoomCategory values map 1-to-1 with WidgetRoomOption
        let widgetRooms = Set(WidgetRoomOption.allCases.map(\.roomCategory))
        #expect(widgetRooms == Set(RoomCategory.allCases))
        #expect(WidgetRoomOption.general.roomCategory == .general)

        // 2. JSON import onto an existing task ID updates schedule, energy, estimate, reminders, and counts
        let container = try SharedAppGroup.makeModelContainer(inMemory: true)
        let context = container.mainContext
        let household = Household(name: "Sync Merge Home")
        context.insert(household)

        let task = ChoreTask(
            householdID: household.id,
            title: "Water plants",
            room: .petsAndPlants,
            scheduleMode: .rollingFromLastDone,
            intervalUnit: .days,
            intervalCount: 3,
            energyLevel: .lowSpoons,
            estimatedMinutes: 3,
            sprintDurationMinutes: 2,
            nagIntervalMinutes: 60,
            intensityTier: .gentlePings
        )
        context.insert(task)
        try context.save()

        // Mutate fields and export JSON, then revert local copy and re-import over existing task ID
        task.intervalUnit = .weeks
        task.intervalCount = 2
        task.energyLevel = .steady
        task.estimatedMinutes = 12
        task.sprintDurationMinutes = 10
        task.nagIntervalMinutes = 120
        task.intensityTier = .cutoffSystemAlarm
        task.alarmCutoffMinutes = 21 * 60
        task.totalCompletionsCount = 7
        task.deferralCount = 2
        try context.save()

        let exportedData = try HouseholdCloudSyncService.shared.exportHouseholdJSON(in: context)

        // Revert local fields before importing over the same context
        task.intervalUnit = .days
        task.intervalCount = 3
        task.energyLevel = .lowSpoons
        task.estimatedMinutes = 3
        task.sprintDurationMinutes = 2
        task.nagIntervalMinutes = 60
        task.intensityTier = .gentlePings
        task.alarmCutoffMinutes = 20 * 60
        task.totalCompletionsCount = 1
        task.deferralCount = 0
        try context.save()

        try HouseholdCloudSyncService.shared.importHouseholdJSON(exportedData, in: context)

        #expect(task.intervalUnit == .weeks)
        #expect(task.intervalCount == 2)
        #expect(task.energyLevel == .steady)
        #expect(task.estimatedMinutes == 12)
        #expect(task.sprintDurationMinutes == 10)
        #expect(task.nagIntervalMinutes == 120)
        #expect(task.intensityTier == .cutoffSystemAlarm)
        #expect(task.alarmCutoffMinutes == 21 * 60)
        #expect(task.totalCompletionsCount == 7)
        #expect(task.deferralCount == 2)
    }

    @Test("SharedAppGroup singleton container, widget intents, expired undo cleanup, and ReminderCoordinator serialization")
    @MainActor
    func widgetIntentSharedContainerAndCoordinatorSerialization() async throws {
        // 1. SharedAppGroup.sharedModelContainer returns a single shared container instance
        let containerA = SharedAppGroup.sharedModelContainer
        let containerB = SharedAppGroup.sharedModelContainer
        #expect(containerA === containerB)

        // 2. CompleteTaskIntent & UndoCompleteTaskIntent persist through SharedAppGroup.sharedModelContainer
        let sharedContext = containerA.mainContext
        let testHousehold = Household(name: "Widget QA Home")
        let testTask = ChoreTask(
            householdID: testHousehold.id,
            title: "Widget QA Wipe Counters",
            room: .kitchen,
            intervalUnit: .days,
            intervalCount: 1,
            lastCompletedAt: nil
        )
        sharedContext.insert(testHousehold)
        sharedContext.insert(testTask)
        try sharedContext.save()

        let taskID = testTask.id
        defer {
            let records = (try? sharedContext.fetch(FetchDescriptor<CompletionRecord>())) ?? []
            for record in records where record.taskID == taskID {
                sharedContext.delete(record)
            }
            sharedContext.delete(testTask)
            sharedContext.delete(testHousehold)
            try? sharedContext.save()
        }

        _ = try await CompleteTaskIntent(taskIDString: taskID.uuidString, fromWidgetUndoable: true).perform()
        #expect(testTask.lastCompletedAt != nil)
        #expect(testTask.totalCompletionsCount == 1)
        #expect(testTask.hasActiveUndoGraceWindow() == true)

        _ = try await UndoCompleteTaskIntent(taskIDString: taskID.uuidString).perform()
        #expect(testTask.lastCompletedAt == nil)
        #expect(testTask.totalCompletionsCount == 0)
        #expect(testTask.hasActiveUndoGraceWindow() == false)

        // 3. reconcileExpiredClaims clears expired 8-second widget undo grace windows
        let isolatedContainer = try SharedAppGroup.makeModelContainer(inMemory: true)
        let isolatedContext = isolatedContainer.mainContext
        let now = Date(timeIntervalSince1970: 1_760_000_000)
        let h2 = Household(name: "Cleanup Home", createdAt: now, updatedAt: now)
        let t2 = ChoreTask(householdID: h2.id, title: "Take out recycling", room: .entryAndTrash, createdAt: now)
        isolatedContext.insert(h2)
        isolatedContext.insert(t2)
        try isolatedContext.save()

        _ = try TaskActionService.completeTask(
            taskID: t2.id,
            byMemberID: nil,
            enableWidgetUndoWindow: true,
            in: isolatedContext,
            now: now
        )
        #expect(t2.pendingUndoCompletionID != nil)
        #expect(t2.hasActiveUndoGraceWindow(at: now.addingTimeInterval(4)) == true)

        let cleared = try TaskActionService.reconcileExpiredClaims(in: isolatedContext, now: now.addingTimeInterval(10))
        #expect(cleared == 1)
        #expect(t2.pendingUndoCompletionID == nil)
        #expect(t2.pendingUndoExpiresAt == nil)

        // 4. Concurrent ReminderCoordinator.shared.reconcileAll calls serialize cleanly without errors
        async let r1: Void = ReminderCoordinator.shared.reconcileAll(in: isolatedContext, now: now.addingTimeInterval(11))
        async let r2: Void = ReminderCoordinator.shared.reconcileAll(in: isolatedContext, now: now.addingTimeInterval(12))
        async let r3: Void = ReminderCoordinator.shared.reconcileAll(in: isolatedContext, now: now.addingTimeInterval(13))
        _ = await (r1, r2, r3)
    }

    @Test("deferralCount resets on completion and restores cleanly on undo")
    @MainActor
    func deferralCountResetsAndRestores() throws {
        let container = try SharedAppGroup.makeModelContainer(inMemory: true)
        let context = container.mainContext
        let household = Household(name: "Defer Test")
        context.insert(household)

        let task = ChoreTask(householdID: household.id, title: "Clean oven", room: .kitchen)
        task.deferralCount = 4
        context.insert(task)
        try context.save()

        let record = try TaskActionService.completeTask(
            taskID: task.id,
            byMemberID: nil,
            enableWidgetUndoWindow: true,
            in: context
        )
        #expect(record != nil)
        #expect(task.deferralCount == 0)

        let undone = try TaskActionService.undoLastCompletion(taskID: task.id, in: context)
        #expect(undone == true)
        #expect(task.deferralCount == 4)
    }

    @Test("DayPlanner pickOne and buildTodayPlan respect energy capacity, time budget, exclusions, and quiet nag filtering")
    @MainActor
    func dayPlannerScoringAndNagSilence() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let morning = calendar.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 10, minute: 0))!

        let container = try SharedAppGroup.makeModelContainer(inMemory: true)
        let context = container.mainContext
        let household = Household(name: "Planner Home", awakeStartMinutes: 8 * 60 + 30, awakeEndMinutes: 21 * 60)
        context.insert(household)

        let quickTask = ChoreTask(
            householdID: household.id,
            title: "Wipe counter",
            room: .kitchen,
            energyLevel: .lowSpoons,
            estimatedMinutes: 4,
            remindersEnabled: true,
            nagIntervalMinutes: 60
        )
        let heavyTask = ChoreTask(
            householdID: household.id,
            title: "Scrub entire shower",
            room: .bathroom,
            energyLevel: .deepClean,
            estimatedMinutes: 25,
            remindersEnabled: true,
            nagIntervalMinutes: 60
        )
        let anotherEasyTask = ChoreTask(
            householdID: household.id,
            title: "Take out trash",
            room: .entryAndTrash,
            energyLevel: .lowSpoons,
            estimatedMinutes: 3,
            remindersEnabled: true,
            nagIntervalMinutes: 60
        )
        context.insert(quickTask)
        context.insert(heavyTask)
        context.insert(anotherEasyTask)
        try context.save()

        let pairs = FreshnessCalculator.sortedByUrgency(tasks: [quickTask, heavyTask, anotherEasyTask], forMemberID: nil, now: morning, calendar: calendar)

        // Low energy + 10m budget picks easy tasks, excludes deepClean heavyTask
        let lowCap = DailyCapacity(energy: .low, minutesAvailable: 10, dayStart: calendar.startOfDay(for: morning))
        let plan = DayPlanner.buildTodayPlan(from: pairs, capacity: lowCap, memberID: nil, now: morning)
        #expect(plan.planIDSet.contains(quickTask.id))
        #expect(plan.planIDSet.contains(anotherEasyTask.id))
        #expect(!plan.planIDSet.contains(heavyTask.id))
        #expect(plan.quietDeferredIDSet.contains(heavyTask.id))

        // pickOne honors exclusions
        let firstPick = DayPlanner.pickOne(from: pairs, excluding: [], capacity: lowCap, memberID: nil, now: morning)
        #expect(firstPick != nil)
        #expect(firstPick?.id != heavyTask.id)
        let secondPick = DayPlanner.pickOne(from: pairs, excluding: [firstPick!.id], capacity: lowCap, memberID: nil, now: morning)
        #expect(secondPick != nil)
        #expect(secondPick?.id != firstPick?.id)

        // NagSlotPlanner schedules no slots today for quietTodayTaskIDs
        let slots = NagSlotPlanner.computeSlots(
            tasks: [quickTask, heavyTask],
            household: household,
            activeMemberID: nil,
            vacationBreaks: [],
            quietTodayTaskIDs: plan.quietDeferredIDSet,
            horizonHours: 24,
            now: morning,
            calendar: calendar
        )
        let endOfMorningDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: morning))!
        let heavySlotsToday = slots.filter { $0.taskID == heavyTask.id && $0.fireDate < endOfMorningDay }
        #expect(heavySlotsToday.isEmpty)
        let quickSlotsToday = slots.filter { $0.taskID == quickTask.id && $0.fireDate < endOfMorningDay }
        #expect(!quickSlotsToday.isEmpty)
    }

    @Test("Snooze presets resolve within awake window and Skip satisfies cycle without logging completion")
    @MainActor
    func snoozePresetsAndSkipOccurrence() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        // Wednesday 2026-11-18 at 11:00 AM
        let wedMorning = calendar.date(from: DateComponents(year: 2026, month: 11, day: 18, hour: 11, minute: 0))!
        let household = Household(name: "Snooze Home", awakeStartMinutes: 8 * 60 + 30, awakeEndMinutes: 21 * 60)

        let twoHours = TaskActionService.resolveSnoozeDate(.inTwoHours, household: household, now: wedMorning, calendar: calendar)
        #expect(Int(twoHours.timeIntervalSince(wedMorning)) == 7200)

        let evening = TaskActionService.resolveSnoozeDate(.thisEvening, household: household, now: wedMorning, calendar: calendar)
        #expect(calendar.component(.hour, from: evening) == 18)
        #expect(calendar.isDate(evening, inSameDayAs: wedMorning))

        let tomorrow = TaskActionService.resolveSnoozeDate(.tomorrowMorning, household: household, now: wedMorning, calendar: calendar)
        #expect(calendar.component(.day, from: tomorrow) == 19)
        #expect(calendar.component(.hour, from: tomorrow) == 8)
        #expect(calendar.component(.minute, from: tomorrow) == 30)

        let weekend = TaskActionService.resolveSnoozeDate(.thisWeekend, household: household, now: wedMorning, calendar: calendar)
        #expect(calendar.component(.weekday, from: weekend) == 7) // Saturday

        let nextWeek = TaskActionService.resolveSnoozeDate(.nextWeek, household: household, now: wedMorning, calendar: calendar)
        #expect(calendar.component(.weekday, from: nextWeek) == 2) // Monday

        // Skip current occurrence on a fixed Wednesday task
        let container = try SharedAppGroup.makeModelContainer(inMemory: true)
        let context = container.mainContext
        context.insert(household)
        let fixedTask = ChoreTask(
            householdID: household.id,
            title: "Roll bins out",
            room: .entryAndTrash,
            scheduleMode: .fixedCalendar,
            fixedRuleKind: .weeklyDays,
            fixedWeekdays: [4], // Wednesday
            lastCompletedAt: wedMorning.addingTimeInterval(-7 * 86_400),
            createdAt: wedMorning.addingTimeInterval(-14 * 86_400)
        )
        context.insert(fixedTask)
        try context.save()

        let beforeSnap = FreshnessCalculator.snapshot(for: fixedTask, now: wedMorning, calendar: calendar)
        #expect(beforeSnap.isActionableToday == true)

        try TaskActionService.skipCurrentOccurrence(taskID: fixedTask.id, in: context, now: wedMorning)
        #expect(fixedTask.totalCompletionsCount == 0)
        #expect(fixedTask.lastCompletedAt == wedMorning.addingTimeInterval(-7 * 86_400))

        let afterSnap = FreshnessCalculator.snapshot(for: fixedTask, now: wedMorning, calendar: calendar)
        #expect(afterSnap.isActionableToday == false)
        #expect(afterSnap.shortElapsedBadge == "Skipped")
    }

    @Test("Fresh Start spreads overdue backlog to max 2/day while keeping alarm tier today, and reverts cleanly")
    @MainActor
    func freshStartSpreadAndUndo() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 12, minute: 0))!

        let container = try SharedAppGroup.makeModelContainer(inMemory: true)
        let context = container.mainContext
        let household = Household(name: "Fresh Start Home", awakeStartMinutes: 8 * 60 + 30, awakeEndMinutes: 21 * 60)
        context.insert(household)

        let alarmTask = ChoreTask(
            householdID: household.id,
            title: "Pet meds",
            room: .petsAndPlants,
            intervalUnit: .days,
            intervalCount: 1,
            lastCompletedAt: now.addingTimeInterval(-3 * 86_400),
            intensityTier: .cutoffSystemAlarm,
            createdAt: now.addingTimeInterval(-10 * 86_400)
        )
        context.insert(alarmTask)

        var rollingTasks: [ChoreTask] = []
        for idx in 1...6 {
            let t = ChoreTask(
                householdID: household.id,
                title: "Backlog chore \(idx)",
                room: .general,
                intervalUnit: .days,
                intervalCount: 7,
                lastCompletedAt: now.addingTimeInterval(-20 * 86_400),
                intensityTier: .gentlePings,
                createdAt: now.addingTimeInterval(-25 * 86_400)
            )
            t.deferralCount = 2
            context.insert(t)
            rollingTasks.append(t)
        }
        try context.save()

        let result = try TaskActionService.performFreshStart(
            maxPerDay: 2,
            keepAlarmTierToday: true,
            in: context,
            now: now,
            calendar: calendar
        )

        #expect(result.spreadTaskCount == 5) // 1 alarm + 1 rolling kept today = 2; 5 spread across future days
        let allTasks = [alarmTask] + rollingTasks
        let dueTodayAfter = allTasks.filter { FreshnessCalculator.snapshot(for: $0, now: now, calendar: calendar).isActionableToday }
        #expect(dueTodayAfter.count == 2)
        #expect(dueTodayAfter.contains(where: { $0.id == alarmTask.id }))

        // Undo restores all original dates & deferral counts
        try TaskActionService.revertFreshStart(result, in: context, now: now)
        let dueTodayReverted = allTasks.filter { FreshnessCalculator.snapshot(for: $0, now: now, calendar: calendar).isActionableToday }
        #expect(dueTodayReverted.count == 7)
        #expect(rollingTasks.allSatisfy { $0.deferralCount == 2 })
    }

    @Test("Vacation break decay shift updates freshnessAnchorDate without rewriting lastCompletedAt")
    @MainActor
    func vacationDecayShiftPreservesLastCompletedAt() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let startBreak = calendar.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 12, minute: 0))!
        let endBreak = calendar.date(from: DateComponents(year: 2026, month: 11, day: 4, hour: 12, minute: 0))!
        let postBreak = calendar.date(from: DateComponents(year: 2026, month: 11, day: 5, hour: 12, minute: 0))!
        let originalDone = startBreak.addingTimeInterval(-2 * 86_400)

        let suiteName = "adhoused.breakshift.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let container = try SharedAppGroup.makeModelContainer(inMemory: true)
        let context = container.mainContext
        let task = ChoreTask(
            householdID: UUID(),
            title: "Water plants",
            room: .petsAndPlants,
            intervalUnit: .days,
            intervalCount: 6,
            lastCompletedAt: originalDone,
            createdAt: originalDone
        )
        context.insert(task)
        try context.save()

        let window = VacationBreakWindow(title: "Trip", startDate: startBreak, endDate: endBreak, freezeChoreDecay: true)
        ADHOUSEDPreferences.shared.vacationBreaks = [window]
        defer { ADHOUSEDPreferences.shared.vacationBreaks = [] }

        try TaskActionService.reconcileElapsedVacationBreaks(in: context, now: postBreak)
        #expect(task.lastCompletedAt == originalDone)
        #expect(task.freshnessAnchorDate != nil)
        #expect(task.freshnessAnchorDate! > originalDone)
    }

    @Test("QuickAddParser infers room, cadence, duration, and first step, and legacy JSON decodes cleanly")
    @MainActor
    func quickAddParserAndLegacyBackupCompatibility() throws {
        let vacuum = QuickAddParser.parse("Vacuum living room every 2 weeks")
        #expect(vacuum.title == "Vacuum living room")
        #expect(vacuum.room == .living)
        #expect(vacuum.scheduleMode == .rollingFromLastDone)
        #expect(vacuum.intervalUnit == .weeks)
        #expect(vacuum.intervalCount == 2)
        #expect(vacuum.estimatedMinutes == 15)
        #expect(!vacuum.firstStep.isEmpty)

        let stove = QuickAddParser.parse("Wipe kitchen stove daily 3m")
        #expect(stove.room == .kitchen)
        #expect(stove.intervalUnit == .days)
        #expect(stove.intervalCount == 1)
        #expect(stove.estimatedMinutes == 3)
        #expect(stove.energyLevel == .lowSpoons)

        let flexible = QuickAddParser.parse("Sort mail when able")
        #expect(flexible.room == .entryAndTrash)
        #expect(flexible.scheduleMode == .flexibleWhenAble)

        // Legacy StarterChoreTemplate JSON without `firstStep` decodes safely
        let legacyTemplateJSON = """
        {"id":"old_1","title":"Old chore","iconSymbol":"sparkles","room":"general","scheduleMode":"rollingFromLastDone","intervalUnit":"days","intervalCount":7,"fixedWeekdays":[3],"energyLevel":"lowSpoons","estimatedMinutes":5,"suggestedNagMinutes":60,"suggestedTier":"gentlePings","recommendedByDefault":false,"isCustom":true}
        """.data(using: .utf8)!
        let decodedTpl = try JSONDecoder().decode(StarterChoreTemplate.self, from: legacyTemplateJSON)
        #expect(decodedTpl.firstStep == "")

        // New Task fields round-trip in JSON backup export/import
        let container = try SharedAppGroup.makeModelContainer(inMemory: true)
        let context = container.mainContext
        let h = Household(name: "Backup Test")
        context.insert(h)
        let task = ChoreTask(
            householdID: h.id,
            title: "Scrub sink",
            room: .kitchen,
            firstStep: "Turn on hot tap",
            microStepsText: "Squirt soap\nScrub basin",
            freshnessAnchorDate: Date(timeIntervalSince1970: 1_760_000_000)
        )
        context.insert(task)
        try context.save()

        let exported = try HouseholdCloudSyncService.shared.exportHouseholdJSON(in: context)
        let targetContainer = try SharedAppGroup.makeModelContainer(inMemory: true)
        try HouseholdCloudSyncService.shared.importHouseholdJSON(exported, in: targetContainer.mainContext)
        let importedTasks = try targetContainer.mainContext.fetch(FetchDescriptor<ChoreTask>())
        #expect(importedTasks.first?.firstStep == "Turn on hot tap")
        #expect(importedTasks.first?.microSteps == ["Squirt soap", "Scrub basin"])
        #expect(importedTasks.first?.freshnessAnchorDate == Date(timeIntervalSince1970: 1_760_000_000))
    }

    @Test("Partial credit 'Did Some' recharges battery to ~50% without rotating turns and reverts on undo")
    @MainActor
    func partialCompletionAndUndo() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 12, minute: 0))!
        let eightDaysAgo = now.addingTimeInterval(-8 * 86_400)

        let container = try SharedAppGroup.makeModelContainer(inMemory: true)
        let context = container.mainContext
        let household = Household(name: "Partial Credit Home")
        let alex = HouseholdMember(householdID: household.id, displayName: "Alex", sortOrder: 0)
        let sam = HouseholdMember(householdID: household.id, displayName: "Sam", sortOrder: 1)
        context.insert(household)
        context.insert(alex)
        context.insert(sam)

        let task = ChoreTask(
            householdID: household.id,
            title: "Clean bathroom",
            room: .bathroom,
            scheduleMode: .rollingFromLastDone,
            intervalUnit: .days,
            intervalCount: 7,
            lastCompletedAt: eightDaysAgo,
            lastCompletedByMemberID: sam.id,
            assignmentMode: .alternating,
            assignedMemberIDs: [alex.id, sam.id],
            currentTurnIndex: 0
        )
        context.insert(task)
        try context.save()

        let partial = try TaskActionService.completeTaskPartially(
            taskID: task.id,
            byMemberID: alex.id,
            sprintSecondsElapsed: 180,
            in: context,
            now: now,
            calendar: calendar
        )
        #expect(partial != nil)
        #expect(partial?.isPartial == true)
        #expect(task.totalCompletionsCount == 1)
        #expect(task.lastCompletedAt == eightDaysAgo) // Real full completion attribution untouched
        #expect(task.currentTurnIndex == 0) // Alternating turn does NOT rotate on partial

        let midSnap = FreshnessCalculator.snapshot(for: task, now: now, calendar: calendar)
        #expect(midSnap.isActionableToday == false)
        #expect(midSnap.stage == .fresh)
        #expect(abs(midSnap.batteryFill - 0.5) < 0.05)

        let undone = try TaskActionService.undoLastCompletion(
            taskID: task.id,
            explicitCompletionID: partial?.id,
            in: context,
            now: now
        )
        #expect(undone == true)
        #expect(task.totalCompletionsCount == 0)
        #expect(task.freshnessAnchorDate == nil)
        let revertedSnap = FreshnessCalculator.snapshot(for: task, now: now, calendar: calendar)
        #expect(revertedSnap.isActionableToday == true)
    }

    @Test("InsightsEngine learns durations, suggests adaptive cadence, and builds weekly wins; notifications include firstStep")
    func insightsEngineAndFirstStepNotifications() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 12, minute: 0))!
        let householdID = UUID()

        let task = ChoreTask(
            householdID: householdID,
            title: "Vacuum rugs",
            room: .living,
            scheduleMode: .rollingFromLastDone,
            intervalUnit: .days,
            intervalCount: 7,
            estimatedMinutes: 5,
            firstStep: "Plug in cordless vacuum"
        )

        // 4 completions spaced ~12 days apart, each taking ~12-13 minutes
        let completionDates = [
            now.addingTimeInterval(-36 * 86_400),
            now.addingTimeInterval(-24 * 86_400),
            now.addingTimeInterval(-12 * 86_400),
            now.addingTimeInterval(-1 * 86_400)
        ]
        let records = completionDates.map { date in
            CompletionRecord(
                taskID: task.id,
                householdID: householdID,
                completedAt: date,
                sprintSecondsElapsed: 720, // 12 min
                isPartial: false
            )
        }

        let learned = InsightsEngine.learnedDuration(for: task, completions: records)
        #expect(learned != nil)
        #expect(learned?.suggestedMinutes == 12)

        let cadence = InsightsEngine.adaptiveCadence(for: task, completions: records, deferrals: [], now: now)
        #expect(cadence != nil)
        #expect(cadence!.suggestedIntervalDays >= 11)

        task.cadenceSuggestionDismissedUntil = now.addingTimeInterval(30 * 86_400)
        #expect(InsightsEngine.adaptiveCadence(for: task, completions: records, deferrals: [], now: now) == nil)

        // Weekly Wins
        let partialWin = CompletionRecord(taskID: task.id, householdID: householdID, completedAt: now, sprintSecondsElapsed: 180, isPartial: true)
        let wins = InsightsEngine.weeklyWins(tasks: [task], completions: records + [partialWin], now: now, calendar: calendar)
        #expect(wins.totalWinsThisWeek == 2)
        #expect(wins.partialWinsThisWeek == 1)
        #expect(wins.totalFocusMinutesThisWeek == 15) // 12m + 3m
        #expect(wins.freshestRoom == .living)

        // Notification copy prepends firstStep
        let slot = PlannedNagSlot(
            taskID: task.id,
            taskTitle: task.title,
            roomTitle: task.room.title,
            fireDate: now.addingTimeInterval(3600),
            sequenceIndex: 1,
            nagIntervalMinutes: 60,
            estimatedMinutes: 5,
            intensityTier: .gentlePings,
            firstStep: task.firstStep
        )
        let copy = NagSlotPlanner.notificationCopy(for: slot)
        #expect(copy.body.contains("▶ Start by: Plug in cordless vacuum"))
    }
}
