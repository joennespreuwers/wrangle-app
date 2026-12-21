#if DEBUG
import Core
import WrangleAPI

/// Keeps jobs in memory. Nothing runs: a test or preview applies the events itself, with ``apply(_:to:)``.
public actor MockJobStore: JobStore {
    public private(set) var plannedRequests = [OffloadRequest]()
    public private(set) var startedRequests = [OffloadRequest]()
    public private(set) var resumptions = [ResumeParams]()
    public private(set) var pausedIDs = [Job.ID]()
    public private(set) var cancelledIDs = [Job.ID]()

    private var values: [Job]
    private var continuations = [AsyncStream<[Job]>.Continuation]()

    private let plan: Plan
    private let planDelay: Duration
    private let changeError: EngineError?

    public init(
        jobs: [Job] = [.safe, .running],
        plan: Plan = .mock,
        planDelay: Duration = .zero,
        changeError: EngineError? = nil
    ) {
        self.values = jobs
        self.plan = plan
        self.planDelay = planDelay
        self.changeError = changeError
    }

    public func jobs() -> AsyncStream<[Job]> {
        let (stream, continuation) = AsyncStream.makeStream(of: [Job].self)
        continuation.yield(values)
        continuations.append(continuation)
        return stream
    }

    public func loadReport(id _: Job.ID) {}

    public func plan(_ request: OffloadRequest) async throws -> Plan {
        plannedRequests.append(request)
        try await Task.sleep(for: planDelay)
        try throwChangeError()
        return plan
    }

    public func start(_ request: OffloadRequest) throws -> Job.ID {
        try throwChangeError()
        startedRequests.append(request)
        return "started"
    }

    public func pause(id: Job.ID) throws {
        try throwChangeError()
        pausedIDs.append(id)
    }

    public func resume(_ params: ResumeParams) throws {
        try throwChangeError()
        resumptions.append(params)
    }

    public func cancel(id: Job.ID) throws {
        try throwChangeError()
        cancelledIDs.append(id)
    }

    /// Changes a job like the daemon would, or adds it.
    public func apply(_ event: Event, to id: Job.ID) {
        if let index = values.firstIndex(where: { $0.id == id }) {
            values[index].apply(event)
        } else {
            var job = Job(id: id)
            job.apply(event)
            values.insert(job, at: 0)
        }
        for continuation in continuations {
            continuation.yield(values)
        }
    }

    private func throwChangeError() throws {
        if let changeError {
            throw changeError
        }
    }
}
#endif
