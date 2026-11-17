import Foundation

public struct QuickAddDraft: Equatable, Sendable {
    public var title: String
    public var room: RoomCategory
    public var iconSymbol: String
    public var scheduleMode: ScheduleMode
    public var intervalUnit: IntervalUnit
    public var intervalCount: Int
    public var estimatedMinutes: Int
    public var energyLevel: EnergyLevel
    public var firstStep: String

    public var scheduleSummary: String {
        switch scheduleMode {
        case .flexibleWhenAble:
            return "When able"
        case .fixedCalendar:
            return "Specific days"
        case .rollingFromLastDone:
            if intervalUnit == .days && intervalCount == 1 { return "Daily" }
            if (intervalUnit == .weeks && intervalCount == 1) || (intervalUnit == .days && intervalCount == 7) {
                return "Weekly"
            }
            if (intervalUnit == .months && intervalCount == 1) || (intervalUnit == .days && intervalCount == 30) {
                return "Monthly"
            }
            let unit = intervalCount == 1 ? intervalUnit.singularLabel : intervalUnit.pluralLabel
            return "Every \(intervalCount) \(unit)"
        }
    }
}

public enum QuickAddParser {
    private struct RoomKeywordRule {
        let keywords: [String]
        let room: RoomCategory
        let iconSymbol: String
    }

    private static let roomRules: [RoomKeywordRule] = [
        RoomKeywordRule(
            keywords: ["dish", "dishwasher", "sink", "stove", "stovetop", "kitchen", "fridge", "refrigerator", "counter", "counters", "coffee", "kettle", "pantry", "grocer", "bottle", "oven", "microwave", "pan", "pot"],
            room: .kitchen,
            iconSymbol: "dishwasher.fill"
        ),
        RoomKeywordRule(
            keywords: ["bath", "bathroom", "toilet", "shower", "tub", "mirror", "towel", "bath mat"],
            room: .bathroom,
            iconSymbol: "shower.fill"
        ),
        RoomKeywordRule(
            keywords: ["bed", "bedroom", "sheet", "sheets", "bedsheet", "pillow", "nightstand", "duvet", "closet", "wardrobe"],
            room: .bedroom,
            iconSymbol: "bed.double.fill"
        ),
        RoomKeywordRule(
            keywords: ["living", "couch", "sofa", "vacuum", "rug", "carpet", "mop", "floor", "dust", "desk", "tv", "table"],
            room: .living,
            iconSymbol: "sofa.fill"
        ),
        RoomKeywordRule(
            keywords: ["laundry", "wash", "washer", "dryer", "fold", "clothes", "hamper", "linen"],
            room: .laundry,
            iconSymbol: "washer.fill"
        ),
        RoomKeywordRule(
            keywords: ["pet", "cat", "dog", "litter", "bowl", "plant", "plants", "water plant", "houseplant", "fish", "walk dog"],
            room: .petsAndPlants,
            iconSymbol: "pawprint.fill"
        ),
        RoomKeywordRule(
            keywords: ["trash", "bin", "bins", "garbage", "recycl", "compost", "mail", "entry", "entryway", "shoe", "porch", "curb"],
            room: .entryAndTrash,
            iconSymbol: "trash.fill"
        )
    ]

    public static func parse(_ rawInput: String) -> QuickAddDraft {
        var working = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)

        // 1. Schedule extraction
        var scheduleMode: ScheduleMode = .rollingFromLastDone
        var intervalUnit: IntervalUnit = .weeks
        var intervalCount = 1

        let patternMap: [(pattern: String, mode: ScheduleMode, unit: IntervalUnit, countFromMatch: Bool)] = [
            (#"(?i)\bwhen\s+able\b"#, .flexibleWhenAble, .weeks, false),
            (#"(?i)\bevery\s+(\d+)\s*(d|days?)\b"#, .rollingFromLastDone, .days, true),
            (#"(?i)\bevery\s+(\d+)\s*(w|wks?|weeks?)\b"#, .rollingFromLastDone, .weeks, true),
            (#"(?i)\bevery\s+(\d+)\s*(mo|mos?|months?)\b"#, .rollingFromLastDone, .months, true),
            (#"(?i)\b(daily|every\s+day)\b"#, .rollingFromLastDone, .days, false),
            (#"(?i)\b(weekly|every\s+week)\b"#, .rollingFromLastDone, .weeks, false),
            (#"(?i)\b(monthly|every\s+month)\b"#, .rollingFromLastDone, .months, false)
        ]

        for entry in patternMap {
            if let regex = try? NSRegularExpression(pattern: entry.pattern),
               let match = regex.firstMatch(in: working, range: NSRange(working.startIndex..., in: working)) {
                scheduleMode = entry.mode
                intervalUnit = entry.unit
                if entry.countFromMatch,
                   match.numberOfRanges > 1,
                   let numRange = Range(match.range(at: 1), in: working),
                   let parsedNum = Int(working[numRange]) {
                    intervalCount = max(1, min(365, parsedNum))
                } else {
                    intervalCount = 1
                }
                if let fullRange = Range(match.range(at: 0), in: working) {
                    working.removeSubrange(fullRange)
                }
                break
            }
        }

        // 2. Duration extraction (e.g. "2m", "15 min", "10 mins", "20 minutes")
        var explicitMinutes: Int? = nil
        if let durRegex = try? NSRegularExpression(pattern: #"(?i)\b(\d{1,3})\s*(min|mins|minutes|m)\b"#),
           let match = durRegex.firstMatch(in: working, range: NSRange(working.startIndex..., in: working)) {
            if match.numberOfRanges > 1,
               let numRange = Range(match.range(at: 1), in: working),
               let parsedMins = Int(working[numRange]) {
                explicitMinutes = max(1, min(120, parsedMins))
            }
            if let fullRange = Range(match.range(at: 0), in: working) {
                working.removeSubrange(fullRange)
            }
        }
        var estimatedMinutes = explicitMinutes ?? 5

        let cleanedTitle = normalizeTitle(working, fallback: rawInput.trimmingCharacters(in: .whitespacesAndNewlines))
        let lowerForInference = (rawInput + " " + cleanedTitle).lowercased()

        // 3. Infer room, icon, and firstStep from matching StarterCatalog template or room keywords
        var room: RoomCategory = .general
        var iconSymbol = "sparkles"
        var firstStep = ""

        var keywordRoom: RoomCategory?
        var keywordIcon: String?
        for rule in roomRules {
            if rule.keywords.contains(where: { lowerForInference.contains($0) }) {
                keywordRoom = rule.room
                keywordIcon = rule.iconSymbol
                break
            }
        }

        if let matchedTemplate = bestTemplateMatch(for: lowerForInference, preferredRoom: keywordRoom) {
            room = matchedTemplate.room
            iconSymbol = matchedTemplate.iconSymbol
            firstStep = matchedTemplate.firstStep
            if explicitMinutes == nil {
                estimatedMinutes = matchedTemplate.estimatedMinutes
            }
        } else if let keywordRoom, let keywordIcon {
            room = keywordRoom
            iconSymbol = keywordIcon
        }

        let energyLevel: EnergyLevel
        if estimatedMinutes <= 5 {
            energyLevel = .lowSpoons
        } else if estimatedMinutes <= 15 {
            energyLevel = .steady
        } else {
            energyLevel = .deepClean
        }

        return QuickAddDraft(
            title: cleanedTitle,
            room: room,
            iconSymbol: iconSymbol,
            scheduleMode: scheduleMode,
            intervalUnit: intervalUnit,
            intervalCount: intervalCount,
            estimatedMinutes: estimatedMinutes,
            energyLevel: energyLevel,
            firstStep: firstStep
        )
    }

    private static let stopWords: Set<String> = [
        "every", "room", "the", "and", "for", "with", "daily", "weekly", "monthly",
        "mins", "min", "minutes", "clean", "wipe", "wash", "clear", "tidy", "check",
        "put", "sort", "take", "empty", "fill", "swap", "make", "scrub", "pick",
        "open", "main", "out", "off", "away", "quick"
    ]

    private static func bestTemplateMatch(for lowerText: String, preferredRoom: RoomCategory?) -> StarterChoreTemplate? {
        let tokens = Set(
            lowerText
                .components(separatedBy: CharacterSet.alphanumerics.inverted)
                .filter { $0.count >= 3 && !stopWords.contains($0) }
        )
        guard !tokens.isEmpty else { return nil }

        var bestMatch: (template: StarterChoreTemplate, score: Int)?
        for tpl in StarterCatalog.allTemplates {
            if let preferredRoom, tpl.room != preferredRoom {
                continue
            }
            let tplTokens = Set(
                tpl.title.lowercased()
                    .components(separatedBy: CharacterSet.alphanumerics.inverted)
                    .filter { $0.count >= 3 && !stopWords.contains($0) }
            )
            let overlap = tokens.intersection(tplTokens).count
            if overlap >= 1 {
                if let current = bestMatch {
                    if overlap > current.score {
                        bestMatch = (tpl, overlap)
                    }
                } else {
                    bestMatch = (tpl, overlap)
                }
            }
        }
        return bestMatch?.template
    }

    private static func normalizeTitle(_ raw: String, fallback: String) -> String {
        let collapsed = raw
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ",-·")))
        let candidate = collapsed.isEmpty ? fallback : collapsed
        guard let first = candidate.first else { return "" }
        return String(first).uppercased() + candidate.dropFirst()
    }
}
