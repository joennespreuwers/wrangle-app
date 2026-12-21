public extension String {
    /// The daemon's messages start in lowercase. Paths and the rest of the text stay as they are.
    var capitalizedSentence: String {
        guard let first else {
            return self
        }

        return first.uppercased() + dropFirst()
    }
}
