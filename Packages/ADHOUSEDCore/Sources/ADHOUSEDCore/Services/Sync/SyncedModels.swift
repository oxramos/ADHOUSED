import Foundation

// Names and kinds of values are the ones version 1 already wrote, so an iPhone that hasn't updated yet keeps working
// in the same home.

extension ChoreTask: SyncedModel {
    static let syncFields: [SyncField<ChoreTask>] = [
        .text("title", \.title),
        .text("iconSymbol", \.iconSymbol),
        .text("roomRaw", \.roomRaw),
        .flag("isArchived", \.isArchived),
        .text("scheduleModeRaw", \.scheduleModeRaw),
        .text("intervalUnitRaw", \.intervalUnitRaw),
        .number("intervalCount", \.intervalCount),
        .text("fixedRuleKindRaw", \.fixedRuleKindRaw),
        .text("fixedWeekdaysCSV", \.fixedWeekdaysCSV),
        .number("fixedDayOfMonth", \.fixedDayOfMonth),
        .text("energyLevelRaw", \.energyLevelRaw),
        .number("estimatedMinutes", \.estimatedMinutes),
        .number("sprintDurationMinutes", \.sprintDurationMinutes),
        .flag("remindersEnabled", \.remindersEnabled),
        .number("nagIntervalMinutes", \.nagIntervalMinutes),
        .text("intensityTierRaw", \.intensityTierRaw),
        .number("alarmCutoffMinutes", \.alarmCutoffMinutes),
        .text("assignmentModeRaw", \.assignmentModeRaw),
        .text("assignedMemberIDsCSV", \.assignedMemberIDsCSV),
        .number("currentTurnIndex", \.currentTurnIndex),
        .person("claimedByMemberID", \.claimedByMemberID),
        .date("claimedExpiresAt", \.claimedExpiresAt),
        .number("totalCompletionsCount", \.totalCompletionsCount),
        .number("deferralCount", \.deferralCount),
        .date("lastCompletedAt", \.lastCompletedAt),
        .person("lastCompletedByMemberID", \.lastCompletedByMemberID),
        .date("pausedUntil", \.pausedUntil),
        .date("deferredUntilDate", \.deferredUntilDate),
        .text("firstStep", \.firstStep),
        .text("microStepsText", \.microStepsText),
        .date("freshnessAnchorDate", \.freshnessAnchorDate)
    ]

    static let syncRules = SyncRules(
        groups: [
            ["scheduleModeRaw", "intervalUnitRaw", "intervalCount", "fixedRuleKindRaw", "fixedWeekdaysCSV", "fixedDayOfMonth"],
            ["assignmentModeRaw", "assignedMemberIDsCSV"],
            ["claimedByMemberID", "claimedExpiresAt"],
            ["deferredUntilDate", "pausedUntil", "deferralCount"],
            ["lastCompletedAt", "lastCompletedByMemberID"]
        ],
        optional: Set(syncFields.filter(\.isOptional).map(\.name)),
        counters: ["totalCompletionsCount"],
        laterDateWins: ["lastCompletedAt"],
        valuesWhenRemoved: ["isArchived": .number(1)]
    )

    var syncRecord: SyncRecord {
        SyncRecord(values: Self.syncFields.values(of: self), editedAt: updatedAt)
    }

    func apply(_ record: SyncRecord) {
        Self.syncFields.apply(record.values, to: self)
        updatedAt = record.editedAt
    }
}

extension HouseholdMember: SyncedModel {
    static let syncFields: [SyncField<HouseholdMember>] = [
        .text("displayName", \.displayName),
        .text("emoji", \.emoji),
        .text("accentHex", \.accentHex),
        .number("sortOrder", \.sortOrder)
    ]

    static let syncRules = SyncRules()

    var syncRecord: SyncRecord {
        SyncRecord(values: Self.syncFields.values(of: self), editedAt: updatedAt ?? .distantPast)
    }

    func apply(_ record: SyncRecord) {
        Self.syncFields.apply(record.values, to: self)
        updatedAt = record.editedAt == .distantPast ? nil : record.editedAt
    }
}

extension CompletionRecord: SyncedModel {
    static let syncFields: [SyncField<CompletionRecord>] = [
        .id("taskUUID", \.taskID),
        .date("completedAt", \.completedAt),
        .person("completedByMemberID", \.completedByMemberID),
        .flag("isPartial", \.isPartial),
        .optionalNumber("sprintSecondsElapsed", \.sprintSecondsElapsed),
        .date("previousLastCompletedAt", \.previousLastCompletedAt),
        .person("previousLastCompletedByMemberID", \.previousLastCompletedByMemberID),
        .number("previousTurnIndex", \.previousTurnIndex),
        .date("previousDeferredUntilDate", \.previousDeferredUntilDate),
        .date("previousPausedUntil", \.previousPausedUntil),
        .number("previousDeferralCount", \.previousDeferralCount),
        .person("previousClaimedByMemberID", \.previousClaimedByMemberID),
        .date("previousClaimedExpiresAt", \.previousClaimedExpiresAt),
        .date("previousFreshnessAnchorDate", \.previousFreshnessAnchorDate)
    ]
}

/// Postponements only travel in files. In a shared home, every iPhone keeps its own.
extension DeferralEvent: SyncedModel {
    static let syncFields: [SyncField<DeferralEvent>] = [
        .id("taskUUID", \.taskID),
        .date("deferredAt", \.deferredAt),
        .person("deferredByMemberID", \.deferredByMemberID),
        .text("reasonTag", \.reasonTag)
    ]
}
