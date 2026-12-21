/// What the daemon found on the card.
public struct JobScan: Equatable, Sendable {
    public let files: UInt64
    public let bytes: UInt64
    /// System junk that isn't copied, such as `.DS_Store`.
    public let ignored: UInt64

    public init(
        files: UInt64,
        bytes: UInt64,
        ignored: UInt64
    ) {
        self.files = files
        self.bytes = bytes
        self.ignored = ignored
    }
}
