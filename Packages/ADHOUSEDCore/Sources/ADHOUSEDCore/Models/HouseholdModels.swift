import Foundation
import SwiftData
import Observation

// MARK: - Core Enumerations

public enum RoomCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case kitchen
    case bathroom
    case bedroom
    case living
    case laundry
    case petsAndPlants
    case entryAndTrash
    case general

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .kitchen: "Kitchen"
        case .bathroom: "Bathroom"
        case .bedroom: "Bedroom"
        case .living: "Living room"
        case .laundry: "Laundry"
        case .petsAndPlants: "Pets & plants"
        case .entryAndTrash: "Entry & trash"
        case .general: "Home & life"
        }
    }

    public var symbolName: String {
        switch self {
        case .kitchen: return "fork.knife"
        case .bathroom: return "shower.fill"
        case .bedroom: return "bed.double.fill"
        case .living: return "sofa.fill"
        case .laundry: return "washer.fill"
        case .petsAndPlants: return "pawprint.fill"
        case .entryAndTrash: return "trash.fill"
        case .general: return "house.fill"
        }
    }

    public var omarchyIconKey: String {
        switch self {
        case .kitchen: return "omarchy:dishes"
        case .bathroom: return "omarchy:droplet"
        case .bedroom: return "omarchy:bed"
        case .living: return "omarchy:sofa"
        case .laundry: return "omarchy:washer"
        case .petsAndPlants: return "omarchy:plant"
        case .entryAndTrash: return "omarchy:trash"
        case .general: return "omarchy:terminal_home"
        }
    }

    public var categoryColorIndex: Int {
        switch self {
        case .kitchen: return 0
        case .bathroom: return 1
        case .bedroom: return 2
        case .living: return 3
        case .laundry: return 4
        case .petsAndPlants: return 5
        case .entryAndTrash: return 6
        case .general: return 7
        }
    }
}

public enum IntervalUnit: String, Codable, CaseIterable, Identifiable, Sendable {
    case days
    case weeks
    case months

    public var id: String { rawValue }

    public var singularLabel: String {
        switch self {
        case .days: return "day"
        case .weeks: return "week"
        case .months: return "month"
        }
    }

    public var pluralLabel: String {
        switch self {
        case .days: return "days"
        case .weeks: return "weeks"
        case .months: return "months"
        }
    }

    public func approximateDays(count: Int) -> Double {
        let safeCount = max(1, count)
        switch self {
        case .days: return Double(safeCount)
        case .weeks: return Double(safeCount * 7)
        case .months: return Double(safeCount * 30)
        }
    }
}

public enum ScheduleMode: String, Codable, CaseIterable, Identifiable, Sendable {
    /// Default mode: next due date is measured relative to when you actually last completed it.
    case rollingFromLastDone
    /// Date-locked mode: tied to specific weekdays (1=Sun...7=Sat) or a day of the month (1...28).
    case fixedCalendar
    /// Low-friction flexible window: open anytime within its cycle (e.g. once a week), never shows as overdue, and can be claimed "for taking" by either person.
    case flexibleWhenAble

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .rollingFromLastDone: "After it's done"
        case .fixedCalendar: "On set days"
        case .flexibleWhenAble: "Whenever I can"
        }
    }

    public var subtitle: String {
        switch self {
        case .rollingFromLastDone: "The clock restarts each time you finish, so it never piles up."
        case .fixedCalendar: "For things tied to a date, like trash pickup or rent."
        case .flexibleWhenAble: "Comes up now and then, and waits until you have time."
        }
    }
}

public enum FixedCalendarRuleKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case weeklyDays
    case monthlyDay

    public var id: String { rawValue }
}

/// Stored raw values preserved for seamless compatibility; all user-facing text uses plain, everyday English.
public enum EnergyLevel: String, Codable, CaseIterable, Identifiable, Sendable {
    case lowSpoons
    case steady
    case deepClean

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .lowSpoons: "Quick & easy"
        case .steady: "Medium"
        case .deepClean: "Big job"
        }
    }

    public var symbolName: String {
        switch self {
        case .lowSpoons: return "leaf.fill"
        case .steady: return "bolt.fill"
        case .deepClean: return "sparkles"
        }
    }
}

public enum ReminderIntensityTier: String, Codable, CaseIterable, Identifiable, Sendable {
    /// Notifications that repeat during the day.
    case gentlePings
    /// Also stays on the Lock Screen and in the Dynamic Island as a Live Activity.
    case stickyLiveActivity
    /// Also rings a system alarm at a set time if the chore still isn't done.
    case cutoffSystemAlarm

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .gentlePings: "Gentle"
        case .stickyLiveActivity: "Sticky"
        case .cutoffSystemAlarm: "Alarm"
        }
    }

    public var explanation: String {
        switch self {
        case .gentlePings: "A notification now and then until it's done."
        case .stickyLiveActivity: "Stays on your Lock Screen until it's done."
        case .cutoffSystemAlarm: "Rings a real alarm at a time you pick if it still isn't done."
        }
    }

    public var symbolName: String {
        switch self {
        case .gentlePings: return "bell.fill"
        case .stickyLiveActivity: return "platter.filled.top.iphone"
        case .cutoffSystemAlarm: return "alarm.fill"
        }
    }
}

public enum AssignmentMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case anyone
    case assigned
    case alternating

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .anyone: return "Anyone"
        case .assigned: return "One person"
        case .alternating: return "Take turns"
        }
    }

    public var subtitle: String {
        switch self {
        case .anyone: return "Whoever gets to it first."
        case .assigned: return "Always the same person."
        case .alternating: return "Moves to the next person each time it's done."
        }
    }

    public var symbolName: String {
        switch self {
        case .anyone: return "person.2.fill"
        case .assigned: return "person.crop.circle.badge.checkmark"
        case .alternating: return "arrow.left.arrow.right"
        }
    }
}

public enum FreshnessStage: String, Codable, CaseIterable, Sendable, Comparable {
    case needsAttentionNow
    case dueToday
    case warming
    case fresh

    private var sortRank: Int {
        switch self {
        case .needsAttentionNow: return 0
        case .dueToday: return 1
        case .warming: return 2
        case .fresh: return 3
        }
    }

    public static func < (lhs: FreshnessStage, rhs: FreshnessStage) -> Bool {
        lhs.sortRank < rhs.sortRank
    }

    public var label: String {
        switch self {
        case .needsAttentionNow: return "Ready for a while"
        case .dueToday: return "Due today"
        case .warming: return "Due soon"
        case .fresh: return "Fresh"
        }
    }
}

// MARK: - Look

public enum DisplayLetteringStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case autoTheme
    case omarchyBlock
    case dimensionalModern

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .autoTheme: "Match theme"
        case .omarchyBlock: "Omarchy blocks"
        case .dimensionalModern: "Plain"
        }
    }
}

public enum IconStylePreference: String, Codable, CaseIterable, Identifiable, Sendable {
    case autoTheme
    case omarchyPixelHUD
    case minimalOutline
    case softMedallion
    case boldBadge

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .autoTheme: "Match theme"
        case .omarchyPixelHUD: "Omarchy glyphs"
        case .minimalOutline: "Outline"
        case .softMedallion: "Soft"
        case .boldBadge: "Bold"
        }
    }
}

public enum ThemeCornerOverride: String, Codable, CaseIterable, Identifiable, Sendable {
    case themeDefault
    case sharpTerminal
    case crispModern
    case softRounded

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .themeDefault: return "Match theme"
        case .sharpTerminal: return "Sharp"
        case .crispModern: return "Crisp"
        case .softRounded: return "Soft"
        }
    }
}

public enum ThemeFontOverride: String, Codable, CaseIterable, Identifiable, Sendable {
    case themeDefault
    case cleanSans
    case softRounded
    case monospaced

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .themeDefault: return "Match theme"
        case .cleanSans: return "Sans"
        case .softRounded: return "Rounded"
        case .monospaced: return "Mono"
        }
    }
}

public struct ThemeColorOverrides: Codable, Hashable, Sendable {
    public var canvasBackgroundHex: String?
    public var cardSurfaceHex: String?
    public var primaryInkHex: String?
    public var accentPrimaryHex: String?
    public var accentSecondaryHex: String?
    public var freshColorHex: String?
    public var dueNowColorHex: String?
    public var cornerStyle: ThemeCornerOverride
    public var fontStyle: ThemeFontOverride

    public init(
        canvasBackgroundHex: String? = nil,
        cardSurfaceHex: String? = nil,
        primaryInkHex: String? = nil,
        accentPrimaryHex: String? = nil,
        accentSecondaryHex: String? = nil,
        freshColorHex: String? = nil,
        dueNowColorHex: String? = nil,
        cornerStyle: ThemeCornerOverride = .themeDefault,
        fontStyle: ThemeFontOverride = .themeDefault
    ) {
        self.canvasBackgroundHex = canvasBackgroundHex
        self.cardSurfaceHex = cardSurfaceHex
        self.primaryInkHex = primaryInkHex
        self.accentPrimaryHex = accentPrimaryHex
        self.accentSecondaryHex = accentSecondaryHex
        self.freshColorHex = freshColorHex
        self.dueNowColorHex = dueNowColorHex
        self.cornerStyle = cornerStyle
        self.fontStyle = fontStyle
    }

    public var hasAnyCustomization: Bool {
        canvasBackgroundHex != nil ||
        cardSurfaceHex != nil ||
        primaryInkHex != nil ||
        accentPrimaryHex != nil ||
        accentSecondaryHex != nil ||
        freshColorHex != nil ||
        dueNowColorHex != nil ||
        cornerStyle != .themeDefault ||
        fontStyle != .themeDefault
    }
}

// MARK: - Themes

public enum ThemeFamily: String, CaseIterable, Identifiable, Sendable {
    case quietAndCalm
    case modernFocus
    case omarchyDesktops
    case omarchyChromatic

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .quietAndCalm: return "Quiet"
        case .modernFocus: return "Cozy"
        case .omarchyDesktops: return "Omarchy desktops"
        case .omarchyChromatic: return "Omarchy retro"
        }
    }

    public var presets: [ThemePreset] {
        ThemePreset.allCases.filter { $0.family == self }
    }
}

public enum ThemePreset: String, Codable, CaseIterable, Identifiable, Sendable {
    // 1. Quiet & Minimal (Low-Stimulation Sanctuary)
    case quietSanctuary
    case japandiMoss
    case nordicDaylight

    // 2. Modern ADHD Focus (Biophilic & Cozy Dopamine)
    case matchaOat
    case lofiDusk
    case oceanicFocus
    case warmTactileBento
    case chunkyNeoBrutalistPop

    // 3. Omarchy · Signature Hyprland Desktops
    case omarchyQuattro        // Tokyo Night
    case omarchyCatppuccin     // Catppuccin Mocha / Latte
    case omarchyKanagawa       // Kanagawa Wave / Lotus
    case omarchyRosePine       // Rosé Pine / Dawn
    case omarchyNord           // Nord Polar Frost
    case omarchyMatteBlack     // Ghostty Matte Black OLED
    case omarchyEverforest     // Everforest Woodland

    // 4. Omarchy · Retro, Cyber & Tonal
    case omarchyGruvbox        // Gruvbox Material
    case omarchyCyberpunk      // Synthwave Cyber
    case quattroMinimal        // Monochrome Slate / Mist
    case quattroAsh            // Mineral Stone / Sand
    case omarchyAmber          // Amber Wave
    case omarchySolarFlare     // Solar Tangerine

    public var id: String { rawValue }

    public var family: ThemeFamily {
        switch self {
        case .quietSanctuary, .japandiMoss, .nordicDaylight:
            return .quietAndCalm
        case .matchaOat, .lofiDusk, .oceanicFocus, .warmTactileBento, .chunkyNeoBrutalistPop:
            return .modernFocus
        case .omarchyQuattro, .omarchyCatppuccin, .omarchyKanagawa, .omarchyRosePine, .omarchyNord, .omarchyMatteBlack, .omarchyEverforest:
            return .omarchyDesktops
        case .omarchyGruvbox, .omarchyCyberpunk, .quattroMinimal, .quattroAsh, .omarchyAmber, .omarchySolarFlare:
            return .omarchyChromatic
        }
    }

    public var title: String {
        switch self {
        case .quietSanctuary: return "Quiet Sanctuary"
        case .japandiMoss: return "Japandi Stone & Moss"
        case .nordicDaylight: return "Nordic Daylight"
        case .matchaOat: return "Matcha & Oat"
        case .lofiDusk: return "Cozy Lo-Fi Dusk"
        case .oceanicFocus: return "Oceanic Deep Teal"
        case .warmTactileBento: return "Warm Linen Bento"
        case .chunkyNeoBrutalistPop: return "Tactile Studio Pop"
        case .omarchyQuattro: return "Omarchy Tokyo Night"
        case .omarchyCatppuccin: return "Omarchy Catppuccin"
        case .omarchyKanagawa: return "Omarchy Kanagawa"
        case .omarchyRosePine: return "Omarchy Rosé Pine"
        case .omarchyNord: return "Omarchy Nord Frost"
        case .omarchyMatteBlack: return "Omarchy Matte Black"
        case .omarchyEverforest: return "Omarchy Everforest"
        case .omarchyGruvbox: return "Omarchy Gruvbox"
        case .omarchyCyberpunk: return "Omarchy Cyberpunk"
        case .quattroMinimal: return "Omarchy Mono Slate"
        case .quattroAsh: return "Omarchy Mineral Ash"
        case .omarchyAmber: return "Omarchy Amber Phosphor"
        case .omarchySolarFlare: return "Omarchy Solar Copper"
        }
    }

    public var shortLabel: String {
        switch self {
        case .quietSanctuary: return "Quiet"
        case .japandiMoss: return "Japandi"
        case .nordicDaylight: return "Nordic"
        case .matchaOat: return "Matcha"
        case .lofiDusk: return "Lo-Fi Dusk"
        case .oceanicFocus: return "Oceanic"
        case .warmTactileBento: return "Bento"
        case .chunkyNeoBrutalistPop: return "Pop"
        case .omarchyQuattro: return "Tokyo Night"
        case .omarchyCatppuccin: return "Catppuccin"
        case .omarchyKanagawa: return "Kanagawa"
        case .omarchyRosePine: return "Rosé Pine"
        case .omarchyNord: return "Nord"
        case .omarchyMatteBlack: return "Matte Black"
        case .omarchyEverforest: return "Everforest"
        case .omarchyGruvbox: return "Gruvbox"
        case .omarchyCyberpunk: return "Cyberpunk"
        case .quattroMinimal: return "Mono Slate"
        case .quattroAsh: return "Ash"
        case .omarchyAmber: return "Amber"
        case .omarchySolarFlare: return "Copper"
        }
    }

    public var subtitle: String {
        switch self {
        case .quietSanctuary:
            return "Warm linen and slate with very little contrast"
        case .japandiMoss:
            return "Limestone, moss and warm walnut"
        case .nordicDaylight:
            return "Airy paper and fjord blue"
        case .matchaOat:
            return "Oat milk, matcha green and soft peach"
        case .lofiDusk:
            return "Plum, lavender and apricot, easy on tired eyes"
        case .oceanicFocus:
            return "Deep sea teal and seafoam"
        case .warmTactileBento:
            return "Warm linen, sage and terracotta"
        case .chunkyNeoBrutalistPop:
            return "Thick borders and cheerful color blocks"
        case .omarchyQuattro:
            return "Tokyo Night with block lettering and JetBrains Mono"
        case .omarchyCatppuccin:
            return "Mocha with lavender, peach and mint. Latte in light"
        case .omarchyKanagawa:
            return "Sumi ink, wave blue, sakura pink and carp gold"
        case .omarchyRosePine:
            return "Iris, seafoam and muted rose. Dawn in light"
        case .omarchyNord:
            return "Polar night, frost blue and aurora green"
        case .omarchyMatteBlack:
            return "Near-black with crisp emerald, no glare"
        case .omarchyEverforest:
            return "Woodland moss and sage"
        case .omarchyGruvbox:
            return "Charcoal, parchment, olive and ochre"
        case .omarchyCyberpunk:
            return "Night city with electric cyan and neon magenta"
        case .quattroMinimal:
            return "Slate and mist with almost no color"
        case .quattroAsh:
            return "Mineral stone. Warm sandstone in light"
        case .omarchyAmber:
            return "Amber phosphor on obsidian"
        case .omarchySolarFlare:
            return "Copper and sunlit terracotta"
        }
    }

    public var isOmarchyQuattroStyle: Bool {
        family == .omarchyDesktops || family == .omarchyChromatic
    }

    public var isQuietMinimalFamily: Bool {
        family == .quietAndCalm
    }

    /// Signature showcase appearance (`nil` = follows system Light/Dark).
    public var signatureIsDark: Bool? {
        switch self {
        case .quietSanctuary, .japandiMoss, .nordicDaylight, .matchaOat, .warmTactileBento, .chunkyNeoBrutalistPop:
            return false
        case .lofiDusk, .oceanicFocus:
            return true
        case .omarchyQuattro, .omarchyCatppuccin, .omarchyKanagawa, .omarchyRosePine, .omarchyNord,
             .omarchyMatteBlack, .omarchyEverforest, .omarchyGruvbox, .omarchyCyberpunk,
             .quattroMinimal, .quattroAsh, .omarchyAmber:
            return true
        case .omarchySolarFlare:
            return false
        }
    }

    public static let recommendedPresets: [ThemePreset] = [
        .quietSanctuary,
        .matchaOat,
        .warmTactileBento,
        .omarchyQuattro,
        .omarchyCatppuccin,
        .omarchyMatteBlack
    ]
}

public enum ColorSchemePreference: String, Codable, CaseIterable, Identifiable, Sendable {
    case signature
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .signature: return "Match theme"
        case .system: return "Match iPhone"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

public enum InitialFreshnessSeed: String, Codable, CaseIterable, Identifiable, Sendable {
    case autoStagger
    case fresh
    case dueSoon
    case dueNow

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .autoStagger: return "Spread out"
        case .fresh: return "Just done"
        case .dueSoon: return "Due soon"
        case .dueNow: return "Due today"
        }
    }
}

// MARK: - SwiftData Models

@Model
public final class Household {
    @Attribute(.unique) public var id: UUID
    public var name: String
    /// Awake start in minutes from midnight (default 8:30 AM = 510)
    public var awakeStartMinutes: Int
    /// Awake end in minutes from midnight (default 9:30 PM = 1290)
    public var awakeEndMinutes: Int
    /// Global "Out of the House / Busy" timed pause expiration
    public var awayPauseUntil: Date?
    public var cloudShareRecordData: Data?
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String = "Our Home",
        awakeStartMinutes: Int = 8 * 60 + 30,
        awakeEndMinutes: Int = 21 * 60 + 30,
        awayPauseUntil: Date? = nil,
        cloudShareRecordData: Data? = nil,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.awakeStartMinutes = awakeStartMinutes
        self.awakeEndMinutes = awakeEndMinutes
        self.awayPauseUntil = awayPauseUntil
        self.cloudShareRecordData = cloudShareRecordData
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public func isCurrentlyPausedAway(at now: Date = .now) -> Bool {
        if let activeBreak = ADHOUSEDPreferences.shared.activeVacationBreak(at: now) {
            return activeBreak.endDate > now
        }
        guard let awayPauseUntil else { return false }
        return awayPauseUntil > now
    }

    public func effectivePauseEnd(at now: Date = .now) -> Date? {
        let breakEnd = ADHOUSEDPreferences.shared.activeVacationBreak(at: now)?.endDate
        let legacyEnd = (awayPauseUntil != nil && awayPauseUntil! > now) ? awayPauseUntil : nil
        return [breakEnd, legacyEnd].compactMap { $0 }.max()
    }
}

@Model
public final class HouseholdMember {
    @Attribute(.unique) public var id: UUID
    public var householdID: UUID
    public var displayName: String
    public var emoji: String
    public var accentHex: String
    public var sortOrder: Int
    public var cloudParticipantID: String?
    public var createdAt: Date
    /// Last local edit. `nil` for members saved before 2.0, which any dated edit supersedes when syncing.
    public var updatedAt: Date? = nil

    public init(
        id: UUID = UUID(),
        householdID: UUID,
        displayName: String,
        emoji: String = "🦊",
        accentHex: String = "#4E9F6E",
        sortOrder: Int = 0,
        cloudParticipantID: String? = nil,
        createdAt: Date = .now,
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.householdID = householdID
        self.displayName = displayName
        self.emoji = emoji
        self.accentHex = accentHex
        self.sortOrder = sortOrder
        self.cloudParticipantID = cloudParticipantID
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

@Model
public final class ChoreTask {
    @Attribute(.unique) public var id: UUID
    public var householdID: UUID
    public var title: String
    public var iconSymbol: String
    public var roomRaw: String
    public var isArchived: Bool

    // Recurrence storage
    public var scheduleModeRaw: String
    public var intervalUnitRaw: String
    public var intervalCount: Int
    public var fixedRuleKindRaw: String
    /// Weekdays 1 (Sun) ... 7 (Sat), encoded as comma-separated ints for rock-solid SwiftData compatibility
    public var fixedWeekdaysCSV: String
    public var fixedDayOfMonth: Int

    // Completion & freshness state
    public var createdAt: Date
    public var updatedAt: Date
    public var lastCompletedAt: Date?
    public var lastCompletedByMemberID: UUID?
    /// Used when user explicitly defers a due task to tomorrow morning
    public var deferredUntilDate: Date?
    public var deferralCount: Int
    public var totalCompletionsCount: Int

    // Effort & Time Scaffolds
    public var energyLevelRaw: String
    public var estimatedMinutes: Int
    public var sprintDurationMinutes: Int

    // Persistent Reminder Config
    public var remindersEnabled: Bool
    public var nagIntervalMinutes: Int
    public var intensityTierRaw: String
    /// Cutoff alarm time in minutes from midnight (default 20:00 = 1200)
    public var alarmCutoffMinutes: Int
    public var pausedUntil: Date?

    // Shared Household Assignment
    public var assignmentModeRaw: String
    /// Ordered UUID strings participating in assignment or alternating turn rotation
    public var assignedMemberIDsCSV: String
    public var currentTurnIndex: Int

    // Low-friction "For Taking" / "I'll Take It" claiming state
    public var claimedByMemberID: UUID? = nil
    public var claimedExpiresAt: Date? = nil

    // 1-Tap Widget Undo Grace Window
    public var pendingUndoCompletionID: UUID?
    public var pendingUndoExpiresAt: Date?

    // Executive-Function Initiation Scaffolds & Non-Shame Freshness Reset Anchor
    public var firstStep: String = ""
    public var microStepsText: String = ""
    public var freshnessAnchorDate: Date? = nil
    public var cadenceSuggestionDismissedUntil: Date? = nil

    // CloudKit sync metadata
    public var ckSystemFields: Data?

    public init(
        id: UUID = UUID(),
        householdID: UUID,
        title: String,
        iconSymbol: String = "sparkles",
        room: RoomCategory = .general,
        scheduleMode: ScheduleMode = .rollingFromLastDone,
        intervalUnit: IntervalUnit = .days,
        intervalCount: Int = 7,
        fixedRuleKind: FixedCalendarRuleKind = .weeklyDays,
        fixedWeekdays: [Int] = [3],
        fixedDayOfMonth: Int = 1,
        lastCompletedAt: Date? = nil,
        lastCompletedByMemberID: UUID? = nil,
        energyLevel: EnergyLevel = .lowSpoons,
        estimatedMinutes: Int = 5,
        sprintDurationMinutes: Int? = nil,
        remindersEnabled: Bool = true,
        nagIntervalMinutes: Int = 60,
        intensityTier: ReminderIntensityTier = .gentlePings,
        alarmCutoffMinutes: Int = 20 * 60,
        assignmentMode: AssignmentMode = .anyone,
        assignedMemberIDs: [UUID] = [],
        currentTurnIndex: Int = 0,
        claimedByMemberID: UUID? = nil,
        claimedExpiresAt: Date? = nil,
        firstStep: String = "",
        microStepsText: String = "",
        freshnessAnchorDate: Date? = nil,
        cadenceSuggestionDismissedUntil: Date? = nil,
        createdAt: Date = .now
    ) {
        self.id = id
        self.householdID = householdID
        self.title = title
        self.iconSymbol = iconSymbol
        self.roomRaw = room.rawValue
        self.isArchived = false
        self.scheduleModeRaw = scheduleMode.rawValue
        self.intervalUnitRaw = intervalUnit.rawValue
        self.intervalCount = max(1, intervalCount)
        self.fixedRuleKindRaw = fixedRuleKind.rawValue
        self.fixedWeekdaysCSV = fixedWeekdays.map(String.init).joined(separator: ",")
        self.fixedDayOfMonth = min(28, max(1, fixedDayOfMonth))
        self.createdAt = createdAt
        self.updatedAt = createdAt
        self.lastCompletedAt = lastCompletedAt
        self.lastCompletedByMemberID = lastCompletedByMemberID
        self.deferredUntilDate = nil
        self.deferralCount = 0
        self.totalCompletionsCount = 0
        self.energyLevelRaw = energyLevel.rawValue
        self.estimatedMinutes = max(1, estimatedMinutes)
        self.sprintDurationMinutes = sprintDurationMinutes ?? min(15, max(2, estimatedMinutes))
        self.remindersEnabled = remindersEnabled
        self.nagIntervalMinutes = max(10, nagIntervalMinutes)
        self.intensityTierRaw = intensityTier.rawValue
        self.alarmCutoffMinutes = alarmCutoffMinutes
        self.pausedUntil = nil
        self.assignmentModeRaw = assignmentMode.rawValue
        self.assignedMemberIDsCSV = assignedMemberIDs.map(\.uuidString).joined(separator: ",")
        self.currentTurnIndex = max(0, currentTurnIndex)
        self.claimedByMemberID = claimedByMemberID
        self.claimedExpiresAt = claimedExpiresAt
        self.pendingUndoCompletionID = nil
        self.pendingUndoExpiresAt = nil
        self.firstStep = firstStep
        self.microStepsText = microStepsText
        self.freshnessAnchorDate = freshnessAnchorDate
        self.cadenceSuggestionDismissedUntil = cadenceSuggestionDismissedUntil
        self.ckSystemFields = nil
    }

    // MARK: Typed Accessors

    public var room: RoomCategory {
        get { RoomCategory(rawValue: roomRaw) ?? .general }
        set { roomRaw = newValue.rawValue }
    }

    public var scheduleMode: ScheduleMode {
        get { ScheduleMode(rawValue: scheduleModeRaw) ?? .rollingFromLastDone }
        set { scheduleModeRaw = newValue.rawValue }
    }

    public var intervalUnit: IntervalUnit {
        get { IntervalUnit(rawValue: intervalUnitRaw) ?? .days }
        set { intervalUnitRaw = newValue.rawValue }
    }

    public var fixedRuleKind: FixedCalendarRuleKind {
        get { FixedCalendarRuleKind(rawValue: fixedRuleKindRaw) ?? .weeklyDays }
        set { fixedRuleKindRaw = newValue.rawValue }
    }

    public var fixedWeekdays: [Int] {
        get {
            fixedWeekdaysCSV
                .split(separator: ",")
                .compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
                .filter { (1...7).contains($0) }
                .sorted()
        }
        set {
            let valid = Array(Set(newValue.filter { (1...7).contains($0) })).sorted()
            fixedWeekdaysCSV = valid.map(String.init).joined(separator: ",")
        }
    }

    public var energyLevel: EnergyLevel {
        get { EnergyLevel(rawValue: energyLevelRaw) ?? .lowSpoons }
        set { energyLevelRaw = newValue.rawValue }
    }

    public var intensityTier: ReminderIntensityTier {
        get { ReminderIntensityTier(rawValue: intensityTierRaw) ?? .gentlePings }
        set { intensityTierRaw = newValue.rawValue }
    }

    public var assignmentMode: AssignmentMode {
        get { AssignmentMode(rawValue: assignmentModeRaw) ?? .anyone }
        set { assignmentModeRaw = newValue.rawValue }
    }

    public var assignedMemberIDs: [UUID] {
        get {
            assignedMemberIDsCSV
                .split(separator: ",")
                .compactMap { UUID(uuidString: String($0).trimmingCharacters(in: .whitespaces)) }
        }
        set {
            assignedMemberIDsCSV = newValue.map(\.uuidString).joined(separator: ",")
        }
    }

    /// Plain-English description of how often reminders repeat on a due day (replaces cryptic `"q60m"`).
    public var reminderIntervalSummary: String {
        if isTaskPaused() {
            return "Alerts paused"
        }
        if scheduleMode == .flexibleWhenAble {
            return remindersEnabled ? "Weekly summary ping" : "No reminders · Silent"
        }
        return Self.humanIntervalText(forMinutes: nagIntervalMinutes, prefix: "Reminds every ")
    }

    public var reminderBadgeIcon: String {
        if scheduleMode == .flexibleWhenAble {
            return remindersEnabled ? "calendar.badge.clock" : "bell.slash"
        }
        return intensityTier == .cutoffSystemAlarm ? "alarm.fill" : "bell.fill"
    }

    public var isFlexibleWhenAble: Bool {
        scheduleMode == .flexibleWhenAble
    }

    /// Returns the member who currently claimed this chore ("I'll Take It"), or `nil` if unclaimed or expired.
    public func activeClaimedByMemberID(at now: Date = .now) -> UUID? {
        guard let claimedByMemberID else { return nil }
        if let expires = claimedExpiresAt, expires <= now {
            return nil
        }
        return claimedByMemberID
    }

    public func isClaimed(by memberID: UUID?, at now: Date = .now) -> Bool {
        guard let memberID, let activeClaim = activeClaimedByMemberID(at: now) else { return false }
        return activeClaim == memberID
    }

    /// Computes the auto-return expiration date at the end of the current calendar week or cycle.
    public func defaultClaimExpirationDate(from now: Date = .now, calendar: Calendar = .current) -> Date {
        let weekEnd = calendar.dateInterval(of: .weekOfYear, for: now)?.end ?? now.addingTimeInterval(7 * 86_400)
        // If claimed near the very end of the week (< 12h left), allow through the end of the next day so it doesn't vanish overnight.
        let effectiveWeekEnd = weekEnd.timeIntervalSince(now) < 12 * 3600
            ? weekEnd.addingTimeInterval(24 * 3600)
            : weekEnd
        let cycleDays = max(1, Int(intervalUnit.approximateDays(count: intervalCount)))
        if cycleDays > 7, let base = lastCompletedAt {
            let cycleEnd = base.addingTimeInterval(Double(cycleDays) * 86_400)
            if cycleEnd > effectiveWeekEnd {
                return cycleEnd
            }
        }
        return effectiveWeekEnd
    }

    public static func humanIntervalText(forMinutes mins: Int, prefix: String = "Every ") -> String {
        if mins == 60 {
            return "\(prefix)1 hr"
        } else if mins > 60 && mins % 60 == 0 {
            return "\(prefix)\(mins / 60) hrs"
        } else if mins > 60 {
            let hrs = mins / 60
            let rem = mins % 60
            return "\(prefix)\(hrs)h \(rem)m"
        } else {
            return "\(prefix)\(mins) min"
        }
    }

    /// Returns the household member currently responsible (claimed member first, or assigned/turn member, or nil if `.anyone`).
    public func responsibleMemberID(at now: Date = .now) -> UUID? {
        if let claimed = activeClaimedByMemberID(at: now) {
            return claimed
        }
        let ids = assignedMemberIDs
        switch assignmentMode {
        case .anyone:
            return nil
        case .assigned:
            return ids.first
        case .alternating:
            guard !ids.isEmpty else { return nil }
            let idx = ((currentTurnIndex % ids.count) + ids.count) % ids.count
            return ids[idx]
        }
    }

    public var responsibleMemberID: UUID? {
        responsibleMemberID(at: .now)
    }

    public func isActionable(forMemberID memberID: UUID?, at now: Date = .now) -> Bool {
        guard let memberID else { return true }
        if let claimed = activeClaimedByMemberID(at: now) {
            return claimed == memberID
        }
        switch assignmentMode {
        case .anyone:
            return true
        case .assigned, .alternating:
            guard let responsible = responsibleMemberID(at: now) else { return true }
            return responsible == memberID
        }
    }

    public func hasActiveUndoGraceWindow(at now: Date = .now) -> Bool {
        guard let expires = pendingUndoExpiresAt, pendingUndoCompletionID != nil else {
            return false
        }
        return expires > now
    }

    public func isTaskPaused(at now: Date = .now) -> Bool {
        guard let pausedUntil else { return false }
        return pausedUntil > now
    }

    public var isQuickLowSpoonWin: Bool {
        energyLevel == .lowSpoons || estimatedMinutes <= 5
    }

    public var microSteps: [String] {
        get {
            microStepsText
                .split(separator: "\n")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        }
        set {
            microStepsText = newValue
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .joined(separator: "\n")
        }
    }

    public var effectiveFreshnessAnchor: Date? {
        [lastCompletedAt, freshnessAnchorDate].compactMap { $0 }.max()
    }
}

@Model
public final class CompletionRecord {
    @Attribute(.unique) public var id: UUID
    public var taskID: UUID
    public var householdID: UUID
    public var completedAt: Date
    public var completedByMemberID: UUID?
    /// Snapshot fields to support lossless 1-tap Undo rollback
    public var previousLastCompletedAt: Date?
    public var previousLastCompletedByMemberID: UUID?
    public var previousTurnIndex: Int
    public var previousDeferredUntilDate: Date?
    public var previousClaimedByMemberID: UUID? = nil
    public var previousClaimedExpiresAt: Date? = nil
    public var previousDeferralCount: Int = 0
    public var previousFreshnessAnchorDate: Date? = nil
    /// Added in 2.0. `nil` for older entries, which didn't remember a pause.
    public var previousPausedUntil: Date? = nil
    public var sprintSecondsElapsed: Int?
    public var isPartial: Bool = false

    public init(
        id: UUID = UUID(),
        taskID: UUID,
        householdID: UUID,
        completedAt: Date = .now,
        completedByMemberID: UUID? = nil,
        previousLastCompletedAt: Date? = nil,
        previousLastCompletedByMemberID: UUID? = nil,
        previousTurnIndex: Int = 0,
        previousDeferredUntilDate: Date? = nil,
        previousClaimedByMemberID: UUID? = nil,
        previousClaimedExpiresAt: Date? = nil,
        previousDeferralCount: Int = 0,
        previousFreshnessAnchorDate: Date? = nil,
        previousPausedUntil: Date? = nil,
        sprintSecondsElapsed: Int? = nil,
        isPartial: Bool = false
    ) {
        self.id = id
        self.taskID = taskID
        self.householdID = householdID
        self.completedAt = completedAt
        self.completedByMemberID = completedByMemberID
        self.previousLastCompletedAt = previousLastCompletedAt
        self.previousLastCompletedByMemberID = previousLastCompletedByMemberID
        self.previousTurnIndex = previousTurnIndex
        self.previousDeferredUntilDate = previousDeferredUntilDate
        self.previousClaimedByMemberID = previousClaimedByMemberID
        self.previousClaimedExpiresAt = previousClaimedExpiresAt
        self.previousDeferralCount = previousDeferralCount
        self.previousFreshnessAnchorDate = previousFreshnessAnchorDate
        self.previousPausedUntil = previousPausedUntil
        self.sprintSecondsElapsed = sprintSecondsElapsed
        self.isPartial = isPartial
    }
}

@Model
public final class DeferralEvent {
    @Attribute(.unique) public var id: UUID
    public var taskID: UUID
    public var householdID: UUID
    public var deferredAt: Date
    public var deferredByMemberID: UUID?
    public var reasonTag: String

    public init(
        id: UUID = UUID(),
        taskID: UUID,
        householdID: UUID,
        deferredAt: Date = .now,
        deferredByMemberID: UUID? = nil,
        reasonTag: String = "Need tomorrow"
    ) {
        self.id = id
        self.taskID = taskID
        self.householdID = householdID
        self.deferredAt = deferredAt
        self.deferredByMemberID = deferredByMemberID
        self.reasonTag = reasonTag
    }
}

// MARK: - Vacation / Break Mode Models (Date & Time Range)

public enum VacationBreakPreset: String, CaseIterable, Identifiable, Sendable {
    case countrysideWeekend
    case longWeekend
    case weekVacation
    case restOfToday
    case quickThreeHours
    case custom

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .countrysideWeekend: return "Weekend away"
        case .longWeekend: return "Three-day trip"
        case .weekVacation: return "Week off"
        case .restOfToday: return "Rest of today"
        case .quickThreeHours: return "Three hours"
        case .custom: return "Pick dates"
        }
    }

    public var defaultTitle: String {
        switch self {
        case .countrysideWeekend: return "Weekend away"
        case .longWeekend: return "Three-day trip"
        case .weekVacation: return "Vacation"
        case .restOfToday: return "Evening off"
        case .quickThreeHours: return "Out for a bit"
        case .custom: return "Break"
        }
    }

    public var iconSymbol: String {
        switch self {
        case .countrysideWeekend: return "tree.fill"
        case .longWeekend: return "tent.fill"
        case .weekVacation: return "suitcase.rolling.fill"
        case .restOfToday: return "moon.stars.fill"
        case .quickThreeHours: return "cup.and.saucer.fill"
        case .custom: return "calendar.badge.clock"
        }
    }

    public func suggestedRange(
        from now: Date = .now,
        awakeStartMinutes: Int = 8 * 60 + 30,
        calendar: Calendar = .current
    ) -> (start: Date, end: Date) {
        let startOfToday = calendar.startOfDay(for: now)
        switch self {
        case .countrysideWeekend:
            let weekday = calendar.component(.weekday, from: now)
            if weekday == 6 {
                let fri5PM = startOfToday.addingTimeInterval(17 * 3600)
                let start = now >= fri5PM ? now : fri5PM
                let sunStart = calendar.date(byAdding: .day, value: 2, to: startOfToday) ?? startOfToday.addingTimeInterval(2 * 86_400)
                let end = sunStart.addingTimeInterval(20 * 3600)
                return (start, end)
            } else if weekday == 7 {
                let sunStart = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? startOfToday.addingTimeInterval(86_400)
                let end = sunStart.addingTimeInterval(20 * 3600)
                return (now, end)
            } else if weekday == 1 {
                let sun8PM = startOfToday.addingTimeInterval(20 * 3600)
                if now < startOfToday.addingTimeInterval(18 * 3600) {
                    return (now, sun8PM)
                } else {
                    let monStart = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? startOfToday.addingTimeInterval(86_400)
                    return (now, monStart.addingTimeInterval(9 * 3600))
                }
            } else {
                let daysUntilFri = (6 - weekday + 7) % 7
                let friStart = calendar.date(byAdding: .day, value: daysUntilFri, to: startOfToday) ?? startOfToday
                let start = friStart.addingTimeInterval(17 * 3600)
                let sunStart = calendar.date(byAdding: .day, value: daysUntilFri + 2, to: startOfToday) ?? friStart.addingTimeInterval(2 * 86_400)
                let end = sunStart.addingTimeInterval(20 * 3600)
                return (start, end)
            }

        case .longWeekend:
            let threeDaysOut = calendar.date(byAdding: .day, value: 3, to: startOfToday) ?? now.addingTimeInterval(3 * 86_400)
            return (now, threeDaysOut.addingTimeInterval(20 * 3600))

        case .weekVacation:
            let sevenDaysOut = calendar.date(byAdding: .day, value: 7, to: startOfToday) ?? now.addingTimeInterval(7 * 86_400)
            return (now, sevenDaysOut.addingTimeInterval(Double(awakeStartMinutes * 60)))

        case .restOfToday:
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? now.addingTimeInterval(86_400)
            return (now, tomorrow.addingTimeInterval(Double(awakeStartMinutes * 60)))

        case .quickThreeHours:
            return (now, now.addingTimeInterval(3 * 3600))

        case .custom:
            let twoDaysOut = calendar.date(byAdding: .day, value: 2, to: startOfToday) ?? now.addingTimeInterval(2 * 86_400)
            return (now, twoDaysOut.addingTimeInterval(20 * 3600))
        }
    }
}

public struct VacationBreakWindow: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var iconSymbol: String
    public var startDate: Date
    public var endDate: Date
    public var freezeChoreDecay: Bool
    public var appliedDecayShiftSeconds: Double
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        title: String = "Break",
        iconSymbol: String = "calendar.badge.clock",
        startDate: Date,
        endDate: Date,
        freezeChoreDecay: Bool = true,
        appliedDecayShiftSeconds: Double = 0,
        createdAt: Date = .now
    ) {
        self.id = id
        self.title = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Break" : title
        self.iconSymbol = iconSymbol
        self.startDate = startDate
        self.endDate = max(startDate.addingTimeInterval(300), endDate)
        self.freezeChoreDecay = freezeChoreDecay
        self.appliedDecayShiftSeconds = appliedDecayShiftSeconds
        self.createdAt = createdAt
    }

    public func isActive(at date: Date = .now) -> Bool {
        date >= startDate && date < endDate
    }

    public func isUpcoming(at date: Date = .now) -> Bool {
        startDate > date && endDate > startDate
    }

    public func contains(_ date: Date) -> Bool {
        date >= startDate && date < endDate
    }

    public var durationHours: Int {
        max(1, Int(round(endDate.timeIntervalSince(startDate) / 3600.0)))
    }

    public func formattedRangeSummary(now: Date = .now, calendar: Calendar = .current) -> String {
        let sameDay = calendar.isDate(startDate, inSameDayAs: endDate)
        let startStr = startDate.formatted(date: .abbreviated, time: .shortened)
        let endStr = sameDay
            ? endDate.formatted(date: .omitted, time: .shortened)
            : endDate.formatted(date: .abbreviated, time: .shortened)
        return "\(startStr) to \(endStr)"
    }
}

/// Household-level configuration for the low-friction "X chores open this week" summary ping.
public struct OpenChoresDigestConfig: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    /// Calendar weekday numbers 1 (Sun) ... 7 (Sat). Default is [2, 5] (Monday & Thursday).
    public var weekdays: [Int]
    /// Hour of day in 24h format (0...23). Default is 19 (7:00 PM).
    public var hour: Int
    public var minute: Int

    public init(
        isEnabled: Bool = true,
        weekdays: [Int] = [2, 5],
        hour: Int = 19,
        minute: Int = 0
    ) {
        self.isEnabled = isEnabled
        let validDays = Array(Set(weekdays.filter { (1...7).contains($0) })).sorted()
        self.weekdays = validDays.isEmpty ? [2, 5] : validDays
        self.hour = min(23, max(6, hour))
        self.minute = min(59, max(0, minute))
    }

    public var summaryText: String {
        guard isEnabled else { return "Off" }
        let symbols = Calendar.current.shortWeekdaySymbols
        let dayNames = weekdays.compactMap { day -> String? in
            guard (1...7).contains(day), symbols.indices.contains(day - 1) else { return nil }
            return symbols[day - 1]
        }.joined(separator: " & ")
        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute
        let timeStr: String
        if let date = Calendar.current.date(from: comps) {
            timeStr = date.formatted(date: .omitted, time: .shortened)
        } else {
            timeStr = "\(hour):00"
        }
        return "\(dayNames) at \(timeStr)"
    }
}

/// What someone said in today's check-in.
public struct DailyCapacity: Codable, Equatable, Sendable {
    public enum Energy: String, Codable, CaseIterable, Identifiable, Sendable {
        case low
        case medium
        case high

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .low: return "Low"
            case .medium: return "Steady"
            case .high: return "High"
            }
        }
    }

    public var energy: Energy
    /// How much time there is from the check-in on. `nil` is no limit.
    public var minutesAvailable: Int?
    public var checkedInAt: Date
    /// How long everything done since took. This comes from the history, so it isn't stored.
    public private(set) var minutesDone = 0

    private enum CodingKeys: String, CodingKey {
        case energy, minutesAvailable
        // Before 2.0 this was only the day.
        case checkedInAt = "dayStart"
    }

    public init(energy: Energy, minutesAvailable: Int?, checkedInAt: Date = .now) {
        self.energy = energy
        self.minutesAvailable = minutesAvailable
        self.checkedInAt = checkedInAt
    }

    /// `nil` is no limit.
    public var minutesLeft: Int? { minutesAvailable.map { max(0, $0 - minutesDone) } }

    public func isCurrentDay(at now: Date = .now, calendar: Calendar = .current) -> Bool {
        calendar.isDate(checkedInAt, inSameDayAs: now)
    }

    /// The same check-in with what someone has done since taken off the time.
    /// - Parameter memberID: Whose check-in it is. In a home of one that's `nil`, because everything counts.
    public func counting(_ history: [CompletionRecord], by memberID: UUID?, of chores: [ChoreTask]) -> DailyCapacity {
        let since = history.filter {
            $0.completedAt >= checkedInAt && (memberID == nil || $0.completedByMemberID == memberID)
        }
        let seconds = since.reduce(0) { total, record in
            total + record.secondsSpent(on: chores.first { $0.id == record.taskID })
        }
        var result = self
        result.minutesDone = Int((Double(seconds) / 60).rounded(.up))
        return result
    }
}

public extension CompletionRecord {
    /// How long it took: what a timer counted, or else what the chore usually takes.
    func secondsSpent(on chore: ChoreTask?) -> Int {
        if let sprintSecondsElapsed, sprintSecondsElapsed > 0 { return sprintSecondsElapsed }
        return max(1, chore?.estimatedMinutes ?? 5) * 60
    }
}
