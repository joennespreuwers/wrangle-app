#if DEBUG
import Core

public struct MockDriveStore: DriveStore {
    private let values: [Drive]

    public init(drives: [Drive] = .mocks) {
        self.values = drives
    }

    public func drives() -> AsyncStream<[Drive]> {
        AsyncStream { continuation in
            continuation.yield(values)
        }
    }

    public func refreshFreeSpace() {}
}
#endif
