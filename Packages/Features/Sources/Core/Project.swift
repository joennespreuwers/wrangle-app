import Foundation

/// A shoot that cards and recorders are added to, often for a whole day.
public struct Project: Codable, Hashable, Identifiable, Sendable {
    /// Relative to a drive, so it's the same on the working drive and the backup.
    public let folder: String
    /// Gives every shoot day a folder of its own.
    public var hasSeveralDays: Bool
    /// The offloads that were added to it, the newest first.
    public var jobIDs: [String]

    public init(
        folder: String,
        hasSeveralDays: Bool = false,
        jobIDs: [String] = []
    ) {
        self.folder = folder
        self.hasSeveralDays = hasSeveralDays
        self.jobIDs = jobIDs
    }

    public var id: String {
        folder
    }

    public var name: String {
        URL(filePath: folder).lastPathComponent
    }

    /// The folders from the project down to this one, or `nil` when it's not in the project. On any drive, also one
    /// that isn't plugged in.
    public func path(of root: String) -> [String]? {
        let parts = root.split(separator: "/").map(String.init)
        let ours = folder.split(separator: "/").map(String.init)
        guard parts.first == "Volumes", parts.dropFirst(2).starts(with: ours) else {
            return nil
        }

        return Array(parts.dropFirst(2 + ours.count))
    }
}
