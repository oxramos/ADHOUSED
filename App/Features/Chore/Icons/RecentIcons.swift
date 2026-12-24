/// The icons picked last, newest first, in a form `AppStorage` can keep.
struct RecentIcons: RawRepresentable {
    private(set) var ids: [String] = []

    init() {}

    init(rawValue: String) {
        ids = rawValue.split(separator: ",").map(String.init)
    }

    var rawValue: String { ids.joined(separator: ",") }

    mutating func add(_ id: String) {
        ids = Array(([id] + ids.filter { $0 != id }).prefix(8))
    }
}
