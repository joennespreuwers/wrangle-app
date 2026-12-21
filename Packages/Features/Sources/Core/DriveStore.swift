public protocol DriveStore: Sendable {
    /// Starts with the mounted drives, and continues with every change.
    func drives() async -> AsyncStream<[Drive]>
}
