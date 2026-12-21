import WrangleAPI

public protocol JobStore: Sendable {
    /// Starts with the current jobs, most recent first, and continues with every change.
    func jobs() async -> AsyncStream<[Job]>
    /// Loads a job's report into the jobs of ``jobs()``.
    func loadReport(id: Job.ID) async throws
    /// Checks an offload without writing anything.
    func plan(_ request: OffloadRequest) async throws -> Plan
    func start(_ request: OffloadRequest) async throws -> Job.ID
    func pause(id: Job.ID) async throws
    func resume(_ params: ResumeParams) async throws
    func cancel(id: Job.ID) async throws
}
