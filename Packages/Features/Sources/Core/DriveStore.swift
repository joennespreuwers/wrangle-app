public protocol DriveStore: Sendable {
    /// Starts with the mounted drives, and continues with every change.
    func drives() async -> AsyncStream<[Drive]>
    /// Measures the free space again. Copying changes it, but no event says so.
    func refreshFreeSpace() async
}
