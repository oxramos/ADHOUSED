import ADHOUSEDCore
import Foundation

/// The icons to choose from, each look only once.
struct IconShelf {
    struct Group: Identifiable {
        let title: String
        let icons: [ChoreIconChoice]

        var id: String { title }
    }

    /// Everything there is, by subject.
    let groups: [Group]
    /// Omarchy themes draw system symbols with glyphs of their own, and one glyph can stand for several symbols.
    private let usesOmarchyGlyphs: Bool

    init(usesOmarchyGlyphs: Bool) {
        self.usesOmarchyGlyphs = usesOmarchyGlyphs
        let subjects: [ChoreIconPack] = [.homeAndRooms, .petsPlantsOutdoor, .techLifeSelfCare]
        let packs = usesOmarchyGlyphs ? [.omarchyPixel] + subjects : subjects + [.omarchyPixel]
        var shown: Set<String> = []
        groups = (packs + [.expressiveEmoji]).compactMap { pack in
            let icons = ChoreIconCatalog.choices(for: pack).filter { icon in
                shown.insert(Self.look(of: icon.id, usesOmarchyGlyphs: usesOmarchyGlyphs)).inserted
            }
            return icons.isEmpty ? nil : Group(title: pack.plainTitle, icons: icons)
        }
    }

    /// Icons that fit a chore: first by its name, then by its room.
    func suggestions(for title: String, in room: RoomCategory, limit: Int = 8) -> [ChoreIconChoice] {
        var icons = QuickAddParser.suggestions(for: title, limit: limit).map(Self.icon(of:))
        let understood = QuickAddParser.parse(title)
        // Sparkles is what the parser falls back on when the name says nothing.
        if understood.iconSymbol != "sparkles" { icons.insert(Self.icon(understood.iconSymbol, label: title), at: 0) }
        icons += [Self.icon(room.symbolName, label: room.title)]
        icons += StarterCatalog.allTemplates.filter { $0.room == room }.map(Self.icon(of:))
        return Array(eachLookOnce(icons).prefix(limit))
    }

    /// Icons with the words in their name, and icons of catalog chores with the words in theirs.
    func matches(for query: String) -> [ChoreIconChoice] {
        let named = groups.flatMap(\.icons).filter { $0.label.localizedStandardContains(query) }
        let used = StarterCatalog.allTemplates.filter { $0.title.localizedStandardContains(query) }
        return eachLookOnce(named + used.map(Self.icon(of:)))
    }

    func icons(_ ids: [String]) -> [ChoreIconChoice] {
        eachLookOnce(ids.map { Self.icon($0, label: $0.replacing("emoji:", with: "")) })
    }

    func looksTheSame(_ one: String, _ other: String) -> Bool {
        look(of: one) == look(of: other)
    }

    private func eachLookOnce(_ icons: [ChoreIconChoice]) -> [ChoreIconChoice] {
        var shown: Set<String> = []
        return icons.filter { shown.insert(look(of: $0.id)).inserted }
    }

    private func look(of id: String) -> String {
        Self.look(of: id, usesOmarchyGlyphs: usesOmarchyGlyphs)
    }

    private static func look(of id: String, usesOmarchyGlyphs: Bool) -> String {
        guard usesOmarchyGlyphs, let glyph = ChoreIconCatalog.mappedOmarchyGlyphKey(for: id) else { return id }
        return "omarchy:\(glyph)"
    }

    private static func icon(of template: StarterChoreTemplate) -> ChoreIconChoice {
        icon(template.iconSymbol, label: template.title)
    }

    /// The catalog's own name for an icon is best. Anything else is named after what it was found with.
    private static func icon(_ id: String, label: String) -> ChoreIconChoice {
        ChoreIconCatalog.allChoices.first { $0.id == id } ?? ChoreIconChoice(id: id, label: label, pack: .homeAndRooms)
    }
}

private extension ChoreIconPack {
    var plainTitle: String {
        switch self {
        case .homeAndRooms: "Home and cleaning"
        case .petsPlantsOutdoor: "Pets, plants and outdoors"
        case .techLifeSelfCare: "Life and self-care"
        case .omarchyPixel: "Omarchy"
        case .expressiveEmoji: "Emoji"
        }
    }
}
