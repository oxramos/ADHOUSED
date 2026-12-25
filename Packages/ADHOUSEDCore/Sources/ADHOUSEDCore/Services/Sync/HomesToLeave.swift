import Foundation

/// Homes this person wants out of, until iCloud has done it.
///
/// Leaving takes a connection. Without this list, an iPhone that was offline at the time would come across the home
/// again later and join it once more.
struct HomesToLeave {
    private static let storageKey = "adhoused.homesToLeave"
    let defaults: UserDefaults

    var all: [HomeLink] {
        guard let data = defaults.data(forKey: Self.storageKey) else { return [] }
        return (try? JSONDecoder().decode([HomeLink].self, from: data)) ?? []
    }

    func contains(_ home: HomeLink) -> Bool {
        all.contains { $0.ownerName == home.ownerName }
    }

    func add(_ home: HomeLink) {
        if !contains(home) { save(all + [home]) }
    }

    func remove(_ home: HomeLink) {
        if contains(home) { save(all.filter { $0.ownerName != home.ownerName }) }
    }

    private func save(_ homes: [HomeLink]) {
        guard let data = try? JSONEncoder().encode(homes) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }
}
