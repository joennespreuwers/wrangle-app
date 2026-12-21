#if DEBUG
import Core
import WrangleAPI

/// Keeps checks in memory. A new check stays running.
public actor MockFolderCheckStore: FolderCheckStore {
    public private(set) var cancelledIDs = [VerifyTask.ID]()

    private var values: [VerifyTask]
    private var continuations = [AsyncStream<[VerifyTask]>.Continuation]()

    private let changeError: EngineError?

    public init(checks: [VerifyTask] = .mocks, changeError: EngineError? = nil) {
        self.values = checks
        self.changeError = changeError
    }

    public func checks() -> AsyncStream<[VerifyTask]> {
        let (stream, continuation) = AsyncStream.makeStream(of: [VerifyTask].self)
        continuation.yield(values)
        continuations.append(continuation)
        return stream
    }

    public func startCheck(path: String) throws -> VerifyTask.ID {
        if let changeError {
            throw changeError
        }

        let check = VerifyTask(
            taskId: "check-\(values.count)",
            path: path,
            state: .running,
            filesDone: 0
        )
        values.insert(check, at: 0)
        for continuation in continuations {
            continuation.yield(values)
        }
        return check.taskId
    }

    public func cancelCheck(id: VerifyTask.ID) {
        cancelledIDs.append(id)
    }
}
#endif
