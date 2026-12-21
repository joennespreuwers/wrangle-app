import WrangleAPI

/// Checks folders that were offloaded earlier against their MHL.
public protocol FolderCheckStore: Sendable {
    /// Starts with this session's checks, most recent first, and continues with every change.
    func checks() async -> AsyncStream<[VerifyTask]>
    func startCheck(path: String) async throws -> VerifyTask.ID
    func cancelCheck(id: VerifyTask.ID) async throws
}

extension VerifyTask: @retroactive Identifiable {
    public var id: String {
        taskId
    }
}
