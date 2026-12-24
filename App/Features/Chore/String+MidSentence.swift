extension String {
    /// For using a phrase such as "Every 2 weeks" inside a sentence. Only the first letter changes, so names of days
    /// further on keep their capital.
    var midSentence: String { prefix(1).lowercased() + dropFirst() }
}
