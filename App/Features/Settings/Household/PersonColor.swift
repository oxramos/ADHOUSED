/// Colors for the ring around someone's avatar.
struct PersonColor: Identifiable {
    let hex: String
    /// For VoiceOver, which can't show a color.
    let name: String

    var id: String { hex }

    static let choices = [
        PersonColor(hex: "#3E9B6C", name: "Green"),
        PersonColor(hex: "#1E93A8", name: "Teal"),
        PersonColor(hex: "#3B66FF", name: "Blue"),
        PersonColor(hex: "#8E5BD6", name: "Purple"),
        PersonColor(hex: "#C2477F", name: "Pink"),
        PersonColor(hex: "#D97736", name: "Orange"),
        PersonColor(hex: "#8A7A1F", name: "Olive"),
        PersonColor(hex: "#6B7280", name: "Gray")
    ]
}
