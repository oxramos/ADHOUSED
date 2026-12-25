import AppIntents
import Foundation

// Raw values and parameter names are stored with widgets already on people's Home Screens. Don't rename them.

public enum WidgetDisplayModeOption: String, AppEnum, Sendable {
    case topDueQueue
    case lowSpoonsQuickWins
    case pinnedChore
    case roomFilter

    public static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Show")
    public static let caseDisplayRepresentations: [WidgetDisplayModeOption: DisplayRepresentation] = [
        .topDueQueue: "What's due today",
        .lowSpoonsQuickWins: "Quick ones only",
        .pinnedChore: "One chore",
        .roomFilter: "One room"
    ]
}

public enum WidgetRoomOption: String, AppEnum, Sendable {
    case kitchen
    case bathroom
    case bedroom
    case living
    case laundry
    case petsAndPlants
    case entryAndTrash
    case general

    public static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Room")
    public static let caseDisplayRepresentations: [WidgetRoomOption: DisplayRepresentation] = [
        .kitchen: "Kitchen",
        .bathroom: "Bathroom",
        .bedroom: "Bedroom",
        .living: "Living room",
        .laundry: "Laundry",
        .petsAndPlants: "Pets & plants",
        .entryAndTrash: "Entry & trash",
        .general: "Home & life"
    ]

    public var roomCategory: RoomCategory {
        RoomCategory(rawValue: rawValue) ?? .kitchen
    }
}

public struct ADHOUSEDWidgetConfigIntent: WidgetConfigurationIntent {
    public static let title: LocalizedStringResource = "Chores"
    public static let description = IntentDescription("Choose which chores this widget shows.")

    @Parameter(title: "Show", default: .topDueQueue)
    public var displayMode: WidgetDisplayModeOption

    @Parameter(title: "Room", default: .kitchen)
    public var roomFilter: WidgetRoomOption

    @Parameter(title: "Chore")
    public var pinnedChore: ChoreEntity?

    @Parameter(title: "Only what's mine to do", default: true)
    public var onlyMyActionableTasks: Bool

    public static var parameterSummary: some ParameterSummary {
        Switch(\.$displayMode) {
            Case(.pinnedChore) {
                Summary("Show \(\.$displayMode)") { \.$pinnedChore }
            }
            Case(.roomFilter) {
                Summary("Show \(\.$displayMode)") {
                    \.$roomFilter
                    \.$onlyMyActionableTasks
                }
            }
            DefaultCase {
                Summary("Show \(\.$displayMode)") { \.$onlyMyActionableTasks }
            }
        }
    }

    public init() {}
}
