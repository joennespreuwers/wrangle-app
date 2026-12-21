import WrangleAPI

/// Something that went wrong with one file or one destination during a run.
public struct JobIssue: Hashable, Sendable {
    public let kind: Kind
    /// The file, relative to the card. `nil` when a whole destination dropped out.
    public let path: String?
    /// Counts from 0. `nil` means the card itself.
    public let destination: UInt32?
    public let reason: String

    init?(_ event: Event) {
        switch event {
        case let .jobRetry(retry):
            self.kind = .retry
            self.path = retry.path
            self.destination = retry.destination
            self.reason = retry.reason

        case let .fileFailed(failure):
            self.kind = .fileFailed
            self.path = failure.path
            self.destination = failure.destination
            self.reason = failure.reason

        case let .destinationUnavailable(loss):
            self.kind = .destinationLost
            self.path = nil
            self.destination = loss.destination
            self.reason = loss.reason

        default:
            return nil
        }
    }

    public enum Kind: Hashable, Sendable {
        /// A bad copy that's copied again. Not a failure by itself.
        case retry
        case fileFailed
        case destinationLost
    }
}
