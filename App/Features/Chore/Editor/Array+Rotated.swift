extension Array {
    /// The same elements in the same order, beginning with another one. An index past the end starts over.
    func rotated(toStartAt index: Int) -> [Element] {
        guard !isEmpty else { return self }
        let start = ((index % count) + count) % count
        return Array(self[start...] + self[..<start])
    }
}
