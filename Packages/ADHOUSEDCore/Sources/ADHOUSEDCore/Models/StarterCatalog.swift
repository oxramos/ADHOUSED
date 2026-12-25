import Foundation

/// A chore to start from: one of the built-in suggestions, or one the person saved to use again.
public struct StarterChoreTemplate: Identifiable, Codable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var iconSymbol: String
    public var room: RoomCategory
    public var scheduleMode: ScheduleMode
    public var intervalUnit: IntervalUnit
    public var intervalCount: Int
    public var fixedWeekdays: [Int]
    public var energyLevel: EnergyLevel
    public var estimatedMinutes: Int
    public var suggestedNagMinutes: Int
    public var suggestedTier: ReminderIntensityTier
    public var recommendedByDefault: Bool
    public var isCustom: Bool
    /// The smallest movement that gets the chore going.
    public var firstStep: String

    public init(
        id: String = "custom_\(UUID().uuidString)",
        title: String,
        iconSymbol: String,
        room: RoomCategory,
        scheduleMode: ScheduleMode = .rollingFromLastDone,
        intervalUnit: IntervalUnit = .days,
        intervalCount: Int = 7,
        fixedWeekdays: [Int] = [3],
        energyLevel: EnergyLevel = .lowSpoons,
        estimatedMinutes: Int = 5,
        suggestedNagMinutes: Int = 60,
        suggestedTier: ReminderIntensityTier = .gentlePings,
        recommendedByDefault: Bool = false,
        isCustom: Bool = false,
        firstStep: String = ""
    ) {
        self.id = id
        self.title = title
        self.iconSymbol = iconSymbol
        self.room = room
        self.scheduleMode = scheduleMode
        self.intervalUnit = intervalUnit
        self.intervalCount = intervalCount
        self.fixedWeekdays = fixedWeekdays
        self.energyLevel = energyLevel
        self.estimatedMinutes = estimatedMinutes
        self.suggestedNagMinutes = suggestedNagMinutes
        self.suggestedTier = suggestedTier
        self.recommendedByDefault = recommendedByDefault
        self.isCustom = isCustom
        self.firstStep = firstStep
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        iconSymbol = try container.decode(String.self, forKey: .iconSymbol)
        room = try container.decode(RoomCategory.self, forKey: .room)
        scheduleMode = try container.decodeIfPresent(ScheduleMode.self, forKey: .scheduleMode) ?? .rollingFromLastDone
        intervalUnit = try container.decodeIfPresent(IntervalUnit.self, forKey: .intervalUnit) ?? .days
        intervalCount = try container.decodeIfPresent(Int.self, forKey: .intervalCount) ?? 7
        fixedWeekdays = try container.decodeIfPresent([Int].self, forKey: .fixedWeekdays) ?? [3]
        energyLevel = try container.decodeIfPresent(EnergyLevel.self, forKey: .energyLevel) ?? .lowSpoons
        estimatedMinutes = try container.decodeIfPresent(Int.self, forKey: .estimatedMinutes) ?? 5
        suggestedNagMinutes = try container.decodeIfPresent(Int.self, forKey: .suggestedNagMinutes) ?? 60
        suggestedTier = try container.decodeIfPresent(ReminderIntensityTier.self, forKey: .suggestedTier) ?? .gentlePings
        recommendedByDefault = try container.decodeIfPresent(Bool.self, forKey: .recommendedByDefault) ?? false
        isCustom = try container.decodeIfPresent(Bool.self, forKey: .isCustom) ?? false
        firstStep = try container.decodeIfPresent(String.self, forKey: .firstStep) ?? ""
    }

    /// "Every week", "Every Tue and Fri", "Every 2 weeks, when you can".
    public var cadenceTag: String {
        switch scheduleMode {
        case .rollingFromLastDone: ChorePhrase.interval(unit: intervalUnit, count: intervalCount)
        case .flexibleWhenAble: ChorePhrase.interval(unit: intervalUnit, count: intervalCount) + ", when you can"
        case .fixedCalendar: ChorePhrase.weekdays(fixedWeekdays)
        }
    }
}

/// The chores ADHOUSED suggests, room by room, with the most common ones first.
public enum StarterCatalog {
    /// The person's own templates, followed by the built-in ones.
    public static var combinedTemplates: [StarterChoreTemplate] {
        ADHOUSEDPreferences.shared.customCatalogTemplates + allTemplates
    }

    public static let allTemplates: [StarterChoreTemplate] = [
        kitchen, bathroom, bedroom, living, laundry, petsAndPlants, entryAndTrash, homeAndLife
    ].flatMap { $0 }

    /// What a built-in chore may be called in someone's home: its title, and the one it had in version 1. Homes that
    /// added it back then keep the old name.
    public static func knownTitles(of template: StarterChoreTemplate) -> [String] {
        [template.title, titlesInVersion1[template.id]].compactMap { $0 }
    }

    /// The templates that have every word of a search, in any order. First come the ones with all of them in the title,
    /// then the ones with some in their old title, their room or another word for the same thing.
    public static func search(_ query: String, in templates: [StarterChoreTemplate]) -> [StarterChoreTemplate] {
        let words = query.split(whereSeparator: \.isWhitespace)
        func isInTitle(_ template: StarterChoreTemplate) -> Bool {
            words.allSatisfy { template.title.localizedStandardContains($0) }
        }
        func isElsewhere(_ template: StarterChoreTemplate) -> Bool {
            let names = (knownTitles(of: template) + [template.room.title]).joined(separator: " ")
            let others = otherWords[template.id]?.split(separator: " ") ?? []
            return words.allSatisfy { word in
                // Other words only count from their start, or "cat" would find "medication".
                names.localizedStandardContains(word) || others.contains { $0.hasPrefix(word.lowercased()) }
            }
        }
        return templates.filter(isInTitle) + templates.filter { !isInTitle($0) && isElsewhere($0) }
    }

    // MARK: - Rooms

    private static let kitchen = [
        chore(
            "kitchen_dishes", "Do the dishes", icon: "dishwasher.fill", in: .kitchen, .every(1, .days),
            minutes: 10, reminder: .stickyLiveActivity, isRecommended: true,
            firstStep: "Put one cup in the dishwasher or the sink"
        ),
        chore(
            "kitchen_counters", "Wipe the counters and stove", icon: "sparkles", in: .kitchen, .every(2, .days),
            minutes: 5, isRecommended: true,
            firstStep: "Wet a cloth and wipe one small spot"
        ),
        chore(
            "kitchen_fridge_toss", "Clear old food out of the fridge", icon: "refrigerator.fill", in: .kitchen,
            .every(1, .weeks), minutes: 5,
            firstStep: "Open the fridge and check one shelf"
        ),
        chore(
            "kitchen_groceries", "Make a grocery list", icon: "cart.fill", in: .kitchen, .every(1, .weeks),
            minutes: 10,
            firstStep: "Write down one thing you're out of"
        ),
        chore(
            "kitchen_lunchboxes", "Pack the lunchboxes", icon: "fork.knife", in: .kitchen, .on([2, 3, 4, 5, 6]),
            minutes: 10,
            firstStep: "Put one lunchbox on the counter"
        ),
        chore(
            "kitchen_sink_scrub", "Scrub the kitchen sink", icon: "sink.fill", in: .kitchen, .every(1, .weeks),
            minutes: 5,
            firstStep: "Squirt a little dish soap into the sink"
        ),
        chore(
            "kitchen_water_bottles", "Wash the water bottles", icon: "waterbottle.fill", in: .kitchen, .every(3, .days),
            minutes: 5,
            firstStep: "Put one bottle in the sink"
        ),
        chore(
            "kitchen_coffee_descale", "Descale the kettle or coffee maker", icon: "cup.and.saucer.fill", in: .kitchen,
            .every(2, .months), minutes: 10,
            firstStep: "Pour out the old water"
        ),
        chore(
            "kitchen_oven", "Clean the oven", icon: "oven.fill", in: .kitchen, .whenAble(every: 3, .months),
            minutes: 30,
            firstStep: "Take out one rack"
        )
    ]

    private static let bathroom = [
        chore(
            "bath_mirror_sink", "Wipe the bathroom sink and mirror", icon: "sink.fill", in: .bathroom, .every(1, .weeks),
            minutes: 5, isRecommended: true,
            firstStep: "Wipe just the faucet"
        ),
        chore(
            "bath_toilet", "Clean the toilet", icon: "toilet.fill", in: .bathroom, .every(1, .weeks),
            minutes: 5, isRecommended: true,
            firstStep: "Squirt cleaner into the bowl"
        ),
        chore(
            "bath_towels", "Put out fresh towels", icon: "bathtub.fill", in: .bathroom, .every(1, .weeks),
            minutes: 3,
            firstStep: "Drop one used towel in the laundry"
        ),
        chore(
            "bath_shower_scrub", "Scrub the shower", icon: "shower.fill", in: .bathroom, .every(2, .weeks),
            minutes: 15, effort: .deepClean,
            firstStep: "Spray one wall"
        ),
        chore(
            "bath_mat_wash", "Wash the bath mat", icon: "washer.fill", in: .bathroom, .every(2, .weeks),
            minutes: 5,
            firstStep: "Carry the mat to the washer"
        ),
        chore(
            "bath_restock", "Restock toilet paper and soap", icon: "cabinet.fill", in: .bathroom, .every(2, .weeks),
            minutes: 5,
            firstStep: "Count the rolls you have left"
        )
    ]

    private static let bedroom = [
        chore(
            "bed_sheets", "Change the bed sheets", icon: "bed.double.fill", in: .bedroom, .every(2, .weeks),
            minutes: 15, reminder: .stickyLiveActivity, isRecommended: true,
            firstStep: "Pull off one pillowcase"
        ),
        chore(
            "bed_make", "Make the bed", icon: "bed.double.fill", in: .bedroom, .every(1, .days),
            minutes: 2,
            firstStep: "Pull the covers up on one side"
        ),
        chore(
            "bed_floordrobe", "Put away the clothes pile", icon: "hanger", in: .bedroom, .every(3, .days),
            minutes: 5,
            firstStep: "Hang up one thing"
        ),
        chore(
            "bed_nightstand", "Clear the nightstand", icon: "mug.fill", in: .bedroom, .every(3, .days),
            minutes: 3,
            firstStep: "Take one cup to the kitchen"
        ),
        chore(
            "bed_air_room", "Air out the bedroom", icon: "wind", in: .bedroom, .every(2, .days),
            minutes: 2,
            firstStep: "Open one window"
        )
    ]

    private static let living = [
        chore(
            "living_surfaces", "Clear the coffee table and sofa", icon: "sofa.fill", in: .living, .every(2, .days),
            minutes: 5, isRecommended: true,
            firstStep: "Fold one blanket"
        ),
        chore(
            "living_vacuum", "Vacuum the floors", icon: "fanblades.fill", in: .living, .every(1, .weeks),
            minutes: 15, isRecommended: true,
            firstStep: "Get the vacuum out of the closet"
        ),
        chore(
            "living_toys", "Put the toys away", icon: "teddybear.fill", in: .living, .every(1, .days),
            minutes: 10,
            firstStep: "Drop one toy in the box"
        ),
        chore(
            "living_desk_reset", "Clear the desk", icon: "desktopcomputer", in: .living, .every(1, .weeks),
            minutes: 10,
            firstStep: "Put the loose papers in one pile"
        ),
        chore(
            "living_mop", "Mop the floors", icon: "drop.triangle.fill", in: .living, .every(2, .weeks),
            minutes: 20,
            firstStep: "Move one chair out of the way"
        ),
        chore(
            "living_dust", "Dust the shelves", icon: "sparkles", in: .living, .every(3, .weeks),
            minutes: 10,
            firstStep: "Dust one shelf"
        )
    ]

    private static let laundry = [
        chore(
            "laundry_wash", "Wash a load of laundry", icon: "washer.fill", in: .laundry, .every(4, .days),
            minutes: 10, reminder: .stickyLiveActivity, isRecommended: true,
            firstStep: "Carry the hamper to the washer"
        ),
        chore(
            "laundry_put_away", "Fold and put away the laundry", icon: "tshirt.fill", in: .laundry, .every(4, .days),
            minutes: 15,
            firstStep: "Fold one shirt"
        ),
        chore(
            "laundry_washer_clean", "Clean the washer", icon: "washer.fill", in: .laundry, .every(1, .months),
            minutes: 5,
            firstStep: "Wipe the edge of the washer door"
        )
    ]

    private static let petsAndPlants = [
        chore(
            "plants_water", "Water the plants", icon: "leaf.fill", in: .petsAndPlants, .every(1, .weeks),
            minutes: 5, isRecommended: true,
            firstStep: "Fill one glass of water"
        ),
        chore(
            "pets_litter", "Scoop the litter box", icon: "tray.full.fill", in: .petsAndPlants, .every(1, .days),
            minutes: 3, reminder: .stickyLiveActivity, remindEvery: 45,
            firstStep: "Open a small bag"
        ),
        chore(
            "pets_water_bowls", "Wash the pet bowls", icon: "pawprint.fill", in: .petsAndPlants, .every(2, .days),
            minutes: 3,
            firstStep: "Put one bowl in the sink"
        ),
        chore(
            "pets_food", "Check the pet food", icon: "cart.fill", in: .petsAndPlants, .every(2, .weeks),
            minutes: 3,
            firstStep: "Look inside the food bag"
        ),
        chore(
            "pets_brush", "Brush the cat or dog", icon: "comb.fill", in: .petsAndPlants, .every(1, .weeks),
            minutes: 10,
            firstStep: "Sit down next to them with the brush"
        ),
        chore(
            "pets_flea_treatment", "Give the flea and tick treatment", icon: "pawprint.fill", in: .petsAndPlants,
            .every(1, .months), minutes: 5,
            firstStep: "Take the box out of the cabinet"
        ),
        chore(
            "garden_lawn", "Mow the lawn", icon: "tree.fill", in: .petsAndPlants, .every(2, .weeks),
            minutes: 30,
            firstStep: "Pick up one thing off the grass"
        )
    ]

    private static let entryAndTrash = [
        chore(
            "trash_kitchen_out", "Take out the trash and recycling", icon: "trash.fill", in: .entryAndTrash,
            .every(3, .days), minutes: 5, reminder: .stickyLiveActivity, isRecommended: true,
            firstStep: "Tie the trash bag closed"
        ),
        chore(
            "trash_curb_night", "Put the bins out for pickup", icon: "arrow.up.bin.fill", in: .entryAndTrash, .on([3]),
            minutes: 5, reminder: .cutoffSystemAlarm, remindEvery: 30,
            firstStep: "Put your shoes on"
        ),
        chore(
            "entry_mail_sort", "Sort the mail", icon: "envelope.open.fill", in: .entryAndTrash, .every(3, .days),
            minutes: 5,
            firstStep: "Put one flyer in the recycling"
        ),
        chore(
            "entry_shoes", "Put away shoes and coats", icon: "hanger", in: .entryAndTrash, .every(3, .days),
            minutes: 5,
            firstStep: "Put one pair of shoes in its place"
        ),
        chore(
            "entry_returns", "Drop off returns and packages", icon: "shippingbox.fill", in: .entryAndTrash,
            .whenAble(every: 2, .weeks), minutes: 20, effort: .steady,
            firstStep: "Put the package by the door"
        )
    ]

    private static let homeAndLife = [
        chore(
            "home_week_ahead", "Look at the week ahead", icon: "calendar", in: .general, .on([1]),
            minutes: 10, isRecommended: true,
            firstStep: "Open your calendar"
        ),
        chore(
            "home_smoke_alarms", "Test the smoke alarms", icon: "sensor.fill", in: .general, .every(1, .months),
            minutes: 5, isRecommended: true,
            firstStep: "Press the button on one alarm"
        ),
        chore(
            "home_bills_admin", "Check and pay the bills", icon: "creditcard.fill", in: .general, .every(2, .weeks),
            minutes: 10,
            firstStep: "Open your banking app"
        ),
        chore(
            "home_paper_pile", "Sort the paper pile", icon: "tray.full.fill", in: .general, .whenAble(every: 1, .months),
            minutes: 15,
            firstStep: "Take the top sheet off the pile"
        ),
        chore(
            "home_prescriptions", "Refill prescriptions", icon: "pills.fill", in: .general, .every(1, .months),
            minutes: 10, reminder: .stickyLiveActivity,
            firstStep: "Count the pills you have left"
        ),
        chore(
            "home_meds_refill", "Fill the pill organizer", icon: "pills.fill", in: .general, .every(1, .weeks),
            minutes: 5,
            firstStep: "Open the first lid"
        ),
        chore(
            "home_school_bag", "Pack the school bag", icon: "backpack.fill", in: .general, .on([2, 3, 4, 5, 6]),
            minutes: 5,
            firstStep: "Take out yesterday's papers"
        ),
        chore(
            "home_backpack_car", "Empty your bag", icon: "backpack.fill", in: .general, .every(1, .weeks),
            minutes: 5,
            firstStep: "Take out one receipt"
        ),
        chore(
            "home_car", "Clean out the car", icon: "car.fill", in: .general, .every(2, .weeks),
            minutes: 10,
            firstStep: "Bring a small bag to the car"
        ),
        chore(
            "home_air_filter", "Clean the air filter", icon: "fanblades.fill", in: .general, .every(1, .months),
            minutes: 5,
            firstStep: "Open the cover"
        ),
        chore(
            "home_backup", "Back up your computer and photos", icon: "externaldrive.fill", in: .general,
            .every(1, .months), minutes: 5,
            firstStep: "Plug in the backup drive"
        ),
        chore(
            "home_birthdays", "Check the birthdays coming up", icon: "birthday.cake.fill", in: .general,
            .every(1, .months), minutes: 10,
            firstStep: "Open next month in your calendar"
        ),
        chore(
            "home_checkups", "Book checkups and the dentist", icon: "stethoscope", in: .general, .every(6, .months),
            minutes: 10,
            firstStep: "Look up one phone number"
        )
    ]

    // MARK: - Writing the catalog

    private enum Rhythm {
        /// This long after it was last done.
        case every(Int, IntervalUnit)
        /// About this often, whenever there's time.
        case whenAble(every: Int, IntervalUnit)
        /// On set days of the week, 1 (Sunday) to 7 (Saturday). They're an example, so people pick their own on adding it.
        case on([Int])
    }

    private static func chore(
        _ id: String,
        _ title: String,
        icon: String,
        in room: RoomCategory,
        _ rhythm: Rhythm,
        minutes: Int,
        effort: EnergyLevel? = nil,
        reminder: ReminderIntensityTier = .gentlePings,
        remindEvery reminderMinutes: Int = 60,
        isRecommended: Bool = false,
        firstStep: String
    ) -> StarterChoreTemplate {
        var template = StarterChoreTemplate(
            id: id,
            title: title,
            iconSymbol: icon,
            room: room,
            energyLevel: effort ?? QuickAddParser.energyLevel(forMinutes: minutes),
            estimatedMinutes: minutes,
            suggestedNagMinutes: reminderMinutes,
            suggestedTier: reminder,
            recommendedByDefault: isRecommended,
            firstStep: firstStep
        )
        switch rhythm {
        case let .every(count, unit):
            (template.intervalCount, template.intervalUnit) = (count, unit)
        case let .whenAble(count, unit):
            template.scheduleMode = .flexibleWhenAble
            (template.intervalCount, template.intervalUnit) = (count, unit)
        case let .on(weekdays):
            template.scheduleMode = .fixedCalendar
            template.fixedWeekdays = weekdays
        }
        return template
    }

    private static let titlesInVersion1 = [
        "kitchen_dishes": "Load or unload dishwasher",
        "kitchen_counters": "Wipe kitchen counters & stovetop",
        "kitchen_sink_scrub": "Scrub kitchen sink & swap sponge",
        "kitchen_fridge_toss": "Clear old leftovers from fridge",
        "kitchen_coffee_descale": "Clean coffee machine / kettle",
        "kitchen_water_bottles": "Wash reusable water bottles",
        "kitchen_groceries": "Check pantry & plan groceries",
        "bath_mirror_sink": "Wipe bathroom sink & mirror",
        "bath_toilet": "Quick brush & wipe toilet",
        "bath_towels": "Swap bath & hand towels",
        "bath_shower_scrub": "Clean shower / tub surfaces",
        "bath_mat_wash": "Wash bath mat",
        "bed_sheets": "Wash & change bedsheets",
        "bed_nightstand": "Clear cups & clutter off nightstand",
        "bed_floordrobe": "Put away chair / floor clothes pile",
        "bed_air_room": "Open windows & air out bedroom",
        "living_surfaces": "5-minute coffee table & couch tidy",
        "living_vacuum": "Vacuum main floors & rugs",
        "living_mop": "Mop hard floors",
        "living_dust": "Dust shelves, TV stand & sills",
        "living_desk_reset": "Clear desk & wipe keyboard/screen",
        "laundry_wash": "Wash & dry a load of laundry",
        "laundry_put_away": "Fold & put away clean laundry",
        "plants_water": "Check & water houseplants",
        "pets_water_bowls": "Wash & refill pet water bowls",
        "pets_litter": "Scoop litter box",
        "pets_brush": "Brush pet coat / trim nails",
        "trash_kitchen_out": "Take out trash & recycling",
        "trash_curb_night": "Roll bins out for pickup",
        "entry_mail_sort": "Sort mail & tidy entryway shoes",
        "home_meds_refill": "Refill weekly pill / vitamin organizer",
        "home_bills_admin": "Quick check on bills & deliveries",
        "home_backpack_car": "Clear out bag / car trash",
        "home_air_filter": "Clean purifier / AC filter"
    ]

    /// Words people may search for that aren't in a chore's names. Someone who types "meds" shouldn't be told that the
    /// catalog has nothing.
    private static let otherWords = [
        "kitchen_dishes": "washing up plates",
        "kitchen_counters": "clean surfaces worktops hob",
        "kitchen_fridge_toss": "clean refrigerator freezer",
        "kitchen_groceries": "shopping supermarket meals",
        "kitchen_lunchboxes": "kids children school",
        "kitchen_sink_scrub": "clean",
        "kitchen_water_bottles": "clean kids children",
        "kitchen_coffee_descale": "limescale",
        "kitchen_oven": "stove baking",
        "bath_mirror_sink": "clean basin",
        "bath_towels": "change wash laundry",
        "bath_mat_wash": "rug laundry",
        "bath_restock": "buy shampoo toothpaste supplies",
        "bed_sheets": "bedding linens duvet laundry",
        "bed_make": "tidy duvet",
        "bed_floordrobe": "tidy closet wardrobe laundry",
        "bed_nightstand": "tidy bedside table",
        "living_surfaces": "clean clutter",
        "living_vacuum": "hoover sweep carpet",
        "living_toys": "tidy kids children playroom",
        "living_desk_reset": "tidy clean office computer",
        "living_mop": "clean wash",
        "living_dust": "clean dusting",
        "laundry_wash": "clothes washing machine dryer",
        "laundry_put_away": "clothes ironing",
        "laundry_washer_clean": "washing machine",
        "plants_water": "garden flowers",
        "pets_litter": "clean cat kitty",
        "pets_water_bowls": "clean cat dog feed",
        "pets_food": "buy cat dog feed",
        "pets_brush": "groom",
        "pets_flea_treatment": "cat dog medicine meds",
        "garden_lawn": "cut grass garden yard",
        "trash_kitchen_out": "garbage rubbish bins",
        "trash_curb_night": "garbage rubbish recycling curb",
        "entry_mail_sort": "post letters",
        "entry_shoes": "tidy hallway entryway jackets",
        "entry_returns": "post office mail parcels",
        "home_week_ahead": "plan planner schedule calendar",
        "home_smoke_alarms": "fire detector battery batteries",
        "home_bills_admin": "money budget bank finances rent",
        "home_paper_pile": "paperwork documents filing",
        "home_prescriptions": "medicine medication meds pills pharmacy",
        "home_meds_refill": "medicine medication meds pills vitamins",
        "home_school_bag": "backpack kids children homework",
        "home_backpack_car": "backpack purse handbag",
        "home_car": "wash vacuum",
        "home_air_filter": "furnace vent conditioner",
        "home_backup": "backup phone icloud hard drive",
        "home_birthdays": "gifts presents cards party",
        "home_checkups": "doctor appointment health"
    ]
}

/// Decides when the chores someone just added come up for the first time.
public enum StarterCatalogSeeder {
    /// The order to add chores in: two quick ones for the first day, then the most frequent first.
    public static func startingOrder(of templates: [StarterChoreTemplate]) -> [StarterChoreTemplate] {
        let indexed = Array(templates.enumerated())
        // Chores for set days or whenever there's time don't start on a day of our choosing.
        let quickest = indexed
            .filter { $0.element.scheduleMode == .rollingFromLastDone }
            .sorted { ($0.element.estimatedMinutes, $0.offset) < ($1.element.estimatedMinutes, $1.offset) }
            .prefix(2)
        let first = Set(quickest.map(\.offset))
        let rest = indexed
            .filter { !first.contains($0.offset) }
            .sorted { (intervalDays(of: $0.element), $0.offset) < (intervalDays(of: $1.element), $1.offset) }
        return (quickest + rest).map(\.element)
    }

    /// When a new chore counts as last done, so it comes up when the seed says.
    ///
    /// With `.autoStagger`, the first two of a batch come up today and the others from tomorrow on, about two a day. That
    /// way adding twenty chores never turns into twenty things to do at once.
    public static func initialLastCompletedDate(
        for template: StarterChoreTemplate,
        seed: InitialFreshnessSeed,
        indexInBatch: Int,
        totalBatchCount: Int,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Date? {
        let interval = intervalDays(of: template)
        let daysAway: Int
        switch seed {
        case .fresh: return now
        case .dueNow: daysAway = 0
        case .dueSoon: daysAway = max(1, Int((interval / 5).rounded()))
        case .autoStagger: daysAway = min(Int(interval), staggeredDay(for: indexInBatch, of: totalBatchCount))
        }

        let today = calendar.startOfDay(for: now)
        let firstDay = startOfDay(daysAway, after: today, calendar: calendar)
        let length = interval * 86_400
        switch template.scheduleMode {
        case .fixedCalendar:
            // Done just before today, a set day that falls on today still counts. Done now, it starts with the next one.
            let isSetDay = template.fixedWeekdays.contains(calendar.component(.weekday, from: now))
            return isSetDay && daysAway > 0 ? now : today.addingTimeInterval(-1)
        case .flexibleWhenAble:
            // Open once 85 percent of the interval has passed.
            return min(now, firstDay.addingTimeInterval(-0.85 * length))
        case .rollingFromLastDone where daysAway == 0:
            let endOfToday = startOfDay(1, after: today, calendar: calendar).addingTimeInterval(-60)
            return endOfToday.addingTimeInterval(-length)
        case .rollingFromLastDone:
            // Due on the day itself, but also once only 5 percent of the interval is left, which is days for a long one.
            let dueDate = firstDay.addingTimeInterval(max(12 * 3600, 0.05 * length))
            return min(now, dueDate.addingTimeInterval(-length))
        }
    }

    /// Two today, then at least two a day, so that even a long list has come up once within two weeks.
    private static func staggeredDay(for index: Int, of count: Int) -> Int {
        guard index >= 2 else { return 0 }
        let perDay = max(2, Int((Double(count - 2) / 14).rounded(.up)))
        return 1 + (index - 2) / perDay
    }

    private static func intervalDays(of template: StarterChoreTemplate) -> Double {
        template.intervalUnit.approximateDays(count: template.intervalCount)
    }

    private static func startOfDay(_ days: Int, after today: Date, calendar: Calendar) -> Date {
        calendar.date(byAdding: .day, value: days, to: today) ?? today.addingTimeInterval(Double(days) * 86_400)
    }
}
