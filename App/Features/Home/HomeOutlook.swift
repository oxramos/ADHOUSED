import ADHOUSEDCore
import Foundation

/// One calm sentence about the home: how it is overall and, if anything is due, where to begin.
enum HomeOutlook {
    static func sentence(freshness: Double, rooms: [RoomSummary]) -> String {
        // The least fresh room gets the mention. Among equals, the one with more to do.
        let neediest = rooms
            .filter { $0.dueCount > 0 }
            .min { ($0.freshness, -$0.dueCount) < ($1.freshness, -$1.dueCount) }

        guard let place = neediest?.room.nameInSentence else {
            return freshness >= 0.66 ? "All fresh. Nothing needs you right now." : "Nothing is due right now."
        }
        return switch freshness {
        case 0.66...: "Mostly fresh. \(place) could use a hand."
        case 0.33..<0.66: "A bit lived in. \(place) could use a hand."
        default: "Ready for some care. \(place) could go first."
        }
    }

    /// "72% fresh", for VoiceOver to read where a ring is shown.
    static func spoken(freshness: Double) -> String {
        "\(freshness.formatted(.percent.precision(.fractionLength(0)))) fresh"
    }
}

private extension RoomCategory {
    var nameInSentence: String {
        switch self {
        case .kitchen: "The kitchen"
        case .bathroom: "The bathroom"
        case .bedroom: "The bedroom"
        case .living: "The living room"
        case .laundry: "The laundry"
        case .petsAndPlants: "The pets and plants"
        case .entryAndTrash: "The entry and trash"
        case .general: "Home and life"
        }
    }
}
