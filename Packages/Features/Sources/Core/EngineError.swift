import Foundation

/// A call to the daemon that failed.
public enum EngineError: Error, Equatable, Sendable, LocalizedError {
    case notConnected
    /// The daemon refused the call, and says why.
    case refused(code: Int64, message: String)
    case invalidReply(message: String)

    public var errorDescription: String? {
        switch self {
        case .notConnected:
            "The Wrangle engine isn’t connected."

        case let .refused(_, message):
            message.capitalizedSentence

        case let .invalidReply(message):
            "The Wrangle engine sent an unexpected reply: \(message)"
        }
    }
}
