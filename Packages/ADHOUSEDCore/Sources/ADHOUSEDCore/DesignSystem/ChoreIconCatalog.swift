import SwiftUI

/// An icon to choose for a chore: a system symbol, an Omarchy glyph (`omarchy:`) or an emoji (`emoji:`).
public struct ChoreIconChoice: Identifiable, Hashable, Sendable {
    public let id: String
    /// What the icon shows. VoiceOver reads it.
    public let label: String
    public let pack: ChoreIconPack
    /// What someone may type to find it, besides the label.
    private let searchWords: String

    public init(id: String, label: String, searchWords: String = "", pack: ChoreIconPack) {
        self.id = id
        self.label = label
        self.searchWords = searchWords
        self.pack = pack
    }

    public func matches(_ query: String) -> Bool {
        label.localizedStandardContains(query) || searchWords.localizedStandardContains(query)
    }
}

/// The subjects that icons are sorted by.
public enum ChoreIconPack: CaseIterable, Sendable {
    case omarchyPixel
    case homeAndRooms
    case petsPlantsOutdoor
    case techLifeSelfCare
    case expressiveEmoji

    public var title: String {
        switch self {
        case .omarchyPixel: "Omarchy"
        case .homeAndRooms: "Home and cleaning"
        case .petsPlantsOutdoor: "Pets, plants and outdoors"
        case .techLifeSelfCare: "Life and self-care"
        case .expressiveEmoji: "Emoji"
        }
    }
}

public enum ChoreIconCatalog {
    public static let allChoices: [ChoreIconChoice] = [
        .init(id: "omarchy:prism", label: "Prism", searchWords: "logo shapes", pack: .omarchyPixel),
        .init(id: "omarchy:arch", label: "Mountain", searchWords: "peak arch", pack: .omarchyPixel),
        .init(id: "omarchy:terminal", label: "Terminal", searchWords: "computer code", pack: .omarchyPixel),
        .init(id: "omarchy:ghost", label: "Ghost", pack: .omarchyPixel),
        .init(id: "omarchy:spark", label: "Sparkle", searchWords: "clean shine star", pack: .omarchyPixel),
        .init(id: "omarchy:dishes", label: "Dishes", searchWords: "kitchen plates washing up", pack: .omarchyPixel),
        .init(id: "omarchy:mug", label: "Mug", searchWords: "coffee tea drink", pack: .omarchyPixel),
        .init(id: "omarchy:fridge", label: "Fridge", searchWords: "kitchen food refrigerator", pack: .omarchyPixel),
        .init(id: "omarchy:trash", label: "Trash can", searchWords: "garbage rubbish bin", pack: .omarchyPixel),
        .init(id: "omarchy:droplet", label: "Water drop", searchWords: "bathroom toilet water", pack: .omarchyPixel),
        .init(id: "omarchy:shower", label: "Shower", searchWords: "bathroom bath", pack: .omarchyPixel),
        .init(id: "omarchy:bed", label: "Bed", searchWords: "bedroom sheets sleep", pack: .omarchyPixel),
        .init(id: "omarchy:sofa", label: "Sofa", searchWords: "living room couch", pack: .omarchyPixel),
        .init(id: "omarchy:washer", label: "Washing machine", searchWords: "laundry clothes washer", pack: .omarchyPixel),
        .init(id: "omarchy:hanger", label: "Hanger", searchWords: "clothes closet wardrobe laundry", pack: .omarchyPixel),
        .init(id: "omarchy:broom", label: "Broom", searchWords: "floor sweep vacuum mop", pack: .omarchyPixel),
        .init(id: "omarchy:plant", label: "Plant", searchWords: "water garden leaf", pack: .omarchyPixel),
        .init(id: "omarchy:cat", label: "Cat", searchWords: "pet litter", pack: .omarchyPixel),
        .init(id: "omarchy:dog", label: "Dog", searchWords: "pet walk", pack: .omarchyPixel),
        .init(id: "omarchy:paw", label: "Paw", searchWords: "pet animal", pack: .omarchyPixel),
        .init(id: "omarchy:desk", label: "Desk", searchWords: "computer work office", pack: .omarchyPixel),
        .init(id: "omarchy:wave", label: "Wave", searchWords: "water sea", pack: .omarchyPixel),
        .init(id: "omarchy:pill", label: "Pill", searchWords: "medicine meds vitamins health", pack: .omarchyPixel),
        .init(id: "omarchy:cart", label: "Shopping bag", searchWords: "groceries food store", pack: .omarchyPixel),
        .init(id: "omarchy:mail", label: "Envelope", searchWords: "mail post bills inbox", pack: .omarchyPixel),
        .init(id: "omarchy:bolt", label: "Lightning bolt", searchWords: "quick energy power", pack: .omarchyPixel),
        .init(id: "omarchy:heart", label: "Heart", searchWords: "health self-care love", pack: .omarchyPixel),
        .init(id: "omarchy:terminal_home", label: "House", searchWords: "home", pack: .omarchyPixel),

        .init(id: "sparkles", label: "Sparkles", searchWords: "clean shine tidy", pack: .homeAndRooms),
        .init(id: "dishwasher.fill", label: "Dishwasher", searchWords: "kitchen dishes plates", pack: .homeAndRooms),
        .init(id: "sink.fill", label: "Sink", searchWords: "kitchen bathroom dishes", pack: .homeAndRooms),
        .init(id: "refrigerator.fill", label: "Fridge", searchWords: "kitchen food refrigerator", pack: .homeAndRooms),
        .init(id: "fork.knife", label: "Fork and knife", searchWords: "kitchen eat dinner meal", pack: .homeAndRooms),
        .init(id: "cup.and.saucer.fill", label: "Cup", searchWords: "coffee tea drink kitchen", pack: .homeAndRooms),
        .init(id: "mug.fill", label: "Mug", searchWords: "coffee tea drink kitchen", pack: .homeAndRooms),
        .init(id: "frying.pan.fill", label: "Frying pan", searchWords: "kitchen cook stove", pack: .homeAndRooms),
        .init(id: "waterbottle.fill", label: "Water bottle", searchWords: "drink", pack: .homeAndRooms),
        .init(id: "shower.fill", label: "Shower", searchWords: "bathroom", pack: .homeAndRooms),
        .init(id: "bathtub.fill", label: "Bathtub", searchWords: "bathroom bath", pack: .homeAndRooms),
        .init(id: "toilet.fill", label: "Toilet", searchWords: "bathroom", pack: .homeAndRooms),
        .init(id: "bed.double.fill", label: "Bed", searchWords: "bedroom sheets sleep", pack: .homeAndRooms),
        .init(id: "sofa.fill", label: "Sofa", searchWords: "living room couch", pack: .homeAndRooms),
        .init(id: "lamp.floor.fill", label: "Floor lamp", searchWords: "light living room", pack: .homeAndRooms),
        .init(id: "washer.fill", label: "Washing machine", searchWords: "laundry clothes washer", pack: .homeAndRooms),
        .init(id: "dryer.fill", label: "Dryer", searchWords: "laundry clothes", pack: .homeAndRooms),
        .init(id: "tshirt.fill", label: "T-shirt", searchWords: "laundry clothes folding", pack: .homeAndRooms),
        .init(id: "hanger", label: "Hanger", searchWords: "clothes closet wardrobe laundry", pack: .homeAndRooms),
        .init(id: "cabinet.fill", label: "Cabinet", searchWords: "closet drawer organize tidy", pack: .homeAndRooms),
        .init(id: "fanblades.fill", label: "Fan", searchWords: "air vacuum dust filter", pack: .homeAndRooms),
        .init(id: "drop.triangle.fill", label: "Cleaning product", searchWords: "mop floor spray wipe", pack: .homeAndRooms),
        .init(id: "trash.fill", label: "Trash can", searchWords: "garbage rubbish bin", pack: .homeAndRooms),
        .init(id: "arrow.up.bin.fill", label: "Bin to take out", searchWords: "trash garbage rubbish curb recycling", pack: .homeAndRooms),

        .init(id: "leaf.fill", label: "Leaf", searchWords: "plant water garden", pack: .petsPlantsOutdoor),
        .init(id: "camera.macro", label: "Flower", searchWords: "plant garden water", pack: .petsPlantsOutdoor),
        .init(id: "tree.fill", label: "Tree", searchWords: "garden yard lawn", pack: .petsPlantsOutdoor),
        .init(id: "pawprint.fill", label: "Paw", searchWords: "pet animal", pack: .petsPlantsOutdoor),
        .init(id: "cat.fill", label: "Cat", searchWords: "pet litter", pack: .petsPlantsOutdoor),
        .init(id: "dog.fill", label: "Dog", searchWords: "pet walk", pack: .petsPlantsOutdoor),
        .init(id: "tray.full.fill", label: "Litter box", searchWords: "cat pet tray", pack: .petsPlantsOutdoor),
        .init(id: "fish.fill", label: "Fish", searchWords: "pet aquarium tank", pack: .petsPlantsOutdoor),
        .init(id: "bird.fill", label: "Bird", searchWords: "pet cage", pack: .petsPlantsOutdoor),
        .init(id: "car.fill", label: "Car", searchWords: "garage wash", pack: .petsPlantsOutdoor),
        .init(id: "bicycle", label: "Bicycle", searchWords: "bike garage", pack: .petsPlantsOutdoor),
        .init(id: "sun.max.fill", label: "Sun", searchWords: "outside daylight morning", pack: .petsPlantsOutdoor),

        .init(id: "desktopcomputer", label: "Computer", searchWords: "desk work office", pack: .techLifeSelfCare),
        .init(id: "laptopcomputer", label: "Laptop", searchWords: "computer desk work office", pack: .techLifeSelfCare),
        .init(id: "keyboard.fill", label: "Keyboard", searchWords: "computer desk", pack: .techLifeSelfCare),
        .init(id: "gamecontroller.fill", label: "Game controller", searchWords: "games console play", pack: .techLifeSelfCare),
        .init(id: "pills.fill", label: "Pills", searchWords: "medicine meds vitamins health", pack: .techLifeSelfCare),
        .init(id: "heart.fill", label: "Heart", searchWords: "health self-care love", pack: .techLifeSelfCare),
        .init(id: "dumbbell.fill", label: "Dumbbell", searchWords: "gym exercise workout", pack: .techLifeSelfCare),
        .init(id: "cart.fill", label: "Shopping cart", searchWords: "groceries food store", pack: .techLifeSelfCare),
        .init(id: "creditcard.fill", label: "Bank card", searchWords: "bills money pay", pack: .techLifeSelfCare),
        .init(id: "envelope.open.fill", label: "Open envelope", searchWords: "mail post letter bills", pack: .techLifeSelfCare),
        .init(id: "backpack.fill", label: "Backpack", searchWords: "bag school pack", pack: .techLifeSelfCare),
        .init(id: "book.fill", label: "Book", searchWords: "read school library", pack: .techLifeSelfCare),

        .init(id: "emoji:🧹", label: "Broom", searchWords: "floor sweep", pack: .expressiveEmoji),
        .init(id: "emoji:🧺", label: "Laundry basket", searchWords: "clothes washing", pack: .expressiveEmoji),
        .init(id: "emoji:🍽️", label: "Plate", searchWords: "dishes dinner kitchen", pack: .expressiveEmoji),
        .init(id: "emoji:🧽", label: "Sponge", searchWords: "clean wipe dishes", pack: .expressiveEmoji),
        .init(id: "emoji:🫧", label: "Bubbles", searchWords: "clean wash soap", pack: .expressiveEmoji),
        .init(id: "emoji:🪴", label: "Potted plant", searchWords: "water garden", pack: .expressiveEmoji),
        .init(id: "emoji:🐈‍⬛", label: "Black cat", searchWords: "pet litter", pack: .expressiveEmoji),
        .init(id: "emoji:🐕", label: "Dog", searchWords: "pet walk", pack: .expressiveEmoji),
        .init(id: "emoji:🛏️", label: "Bed", searchWords: "bedroom sheets sleep", pack: .expressiveEmoji),
        .init(id: "emoji:🛋️", label: "Couch", searchWords: "sofa living room", pack: .expressiveEmoji),
        .init(id: "emoji:☕", label: "Coffee", searchWords: "tea drink cup", pack: .expressiveEmoji),
        .init(id: "emoji:🗑️", label: "Trash can", searchWords: "garbage rubbish bin", pack: .expressiveEmoji),
        .init(id: "emoji:🛒", label: "Shopping cart", searchWords: "groceries food store", pack: .expressiveEmoji),
        .init(id: "emoji:💊", label: "Pill", searchWords: "medicine meds vitamins health", pack: .expressiveEmoji),
        .init(id: "emoji:💻", label: "Laptop", searchWords: "computer desk work", pack: .expressiveEmoji),
        .init(id: "emoji:🧘", label: "Meditation", searchWords: "calm yoga rest self-care", pack: .expressiveEmoji)
    ]

    public static func choices(for pack: ChoreIconPack) -> [ChoreIconChoice] {
        allChoices.filter { $0.pack == pack }
    }

    /// The Omarchy glyph that shows the same thing as a system symbol.
    public static func mappedOmarchyGlyphKey(for symbol: String) -> String? {
        if symbol.hasPrefix("omarchy:") {
            return String(symbol.dropFirst("omarchy:".count))
        }
        switch symbol {
        case "dishwasher.fill", "fork.knife", "sink.fill", "frying.pan.fill":
            return "dishes"
        case "cup.and.saucer.fill", "mug.fill", "waterbottle.fill":
            return "mug"
        case "refrigerator.fill":
            return "fridge"
        case "trash.fill", "arrow.up.bin.fill":
            return "trash"
        case "shower.fill", "bathtub.fill":
            return "shower"
        case "toilet.fill", "drop.fill", "spigot.fill":
            return "droplet"
        case "bed.double.fill", "moon.stars.fill":
            return "bed"
        case "sofa.fill", "lamp.floor.fill":
            return "sofa"
        case "washer.fill", "dryer.fill":
            return "washer"
        case "tshirt.fill", "hanger", "cabinet.fill":
            return "hanger"
        case "fanblades.fill", "drop.triangle.fill", "wind":
            return "broom"
        case "leaf.fill", "camera.macro", "tree.fill":
            return "plant"
        case "cat.fill", "tray.full.fill":
            return "cat"
        case "dog.fill":
            return "dog"
        case "pawprint.fill", "comb.fill", "fish.fill", "bird.fill":
            return "paw"
        case "desktopcomputer", "laptopcomputer", "keyboard.fill", "gamecontroller.fill":
            return "desk"
        case "pills.fill":
            return "pill"
        case "cart.fill", "backpack.fill":
            return "cart"
        case "envelope.open.fill", "envelope.fill", "creditcard.fill":
            return "mail"
        case "bolt.fill":
            return "bolt"
        case "heart.fill", "heart.text.square.fill":
            return "heart"
        case "house.fill":
            return "terminal_home"
        case "sparkles", "sparkles.rectangle.stack.fill", "aqi.medium", "plus.square.on.square":
            return "spark"
        case "icloud.and.arrow.up.fill":
            return "prism"
        default:
            return nil
        }
    }

    /// A system symbol that shows the same thing, for places that can only draw those.
    public static func fallbackSystemSymbol(for iconString: String) -> String {
        if iconString.hasPrefix("omarchy:") {
            let key = String(iconString.dropFirst("omarchy:".count))
            switch key {
            case "dishes": return "dishwasher.fill"
            case "mug": return "mug.fill"
            case "fridge": return "refrigerator.fill"
            case "trash": return "trash.fill"
            case "droplet": return "drop.fill"
            case "shower": return "shower.fill"
            case "bed": return "bed.double.fill"
            case "sofa": return "sofa.fill"
            case "washer": return "washer.fill"
            case "hanger": return "hanger"
            case "broom": return "sparkles"
            case "plant": return "leaf.fill"
            case "cat": return "cat.fill"
            case "dog": return "dog.fill"
            case "paw": return "pawprint.fill"
            case "desk": return "desktopcomputer"
            case "terminal", "ghost", "arch", "prism": return "terminal.fill"
            case "wave": return "water.waves"
            case "pill": return "pills.fill"
            case "cart": return "cart.fill"
            case "mail": return "envelope.fill"
            case "bolt": return "bolt.fill"
            case "heart": return "heart.fill"
            case "terminal_home": return "house.fill"
            default: return "sparkles"
            }
        }
        if iconString.hasPrefix("emoji:") {
            return "sparkles"
        }
        return iconString
    }
}
