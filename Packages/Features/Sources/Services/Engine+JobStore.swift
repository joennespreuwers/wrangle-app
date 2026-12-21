import Core
import Foundation
import WrangleAPI

extension Engine: JobStore {
    func jobs() -> AsyncStream<[Job]> {
        jobList.makeStream { [weak self] id in
            Task {
                await self?.removeJobStream(id: id)
            }
        }
    }

    func loadReport(id: Job.ID) async throws {
        let wasActive = job(id: id)?.isActive == true
        let detail = try await callSeparately(Methods.jobGet, JobRef(jobId: id))
        // Resumed in the meantime: this is the report of the run before.
        guard wasActive || job(id: id)?.isActive != true else {
            return
        }

        updateJob(id: id) { job in
            job.update(with: detail)
        }
    }

    func plan(_ request: OffloadRequest) async throws -> Plan {
        try await callSeparately(Methods.jobPlan, request)
    }

    func start(_ request: OffloadRequest) async throws -> Job.ID {
        let started = try await call(Methods.jobStart, request)
        // The events can take a moment, and the app shows the job at once.
        updateJob(id: started.jobId) { job in
            job.identify(with: request)
        }
        return started.jobId
    }

    func pause(id: Job.ID) async throws {
        _ = try await call(Methods.jobPause, JobRef(jobId: id))
    }

    func resume(_ params: ResumeParams) async throws {
        _ = try await call(Methods.jobResume, params)
    }

    func cancel(id: Job.ID) async throws {
        _ = try await call(Methods.jobCancel, JobRef(jobId: id))
        // Cancelling a paused job changes its stored report, without a new run.
        if job(id: id)?.isActive == false {
            try await loadReport(id: id)
        }
    }
}

// MARK: - Updates

extension Engine {
    func reloadJobs() async throws {
        let infos = try await call(Methods.jobList, ListParams(limit: 200))
        let cards = try await call(Methods.cardList, CardListParams(sinceUnix: 0, limit: 200))

        var list = infos.map { info in
            var job = job(id: info.jobId) ?? Job(id: info.jobId)
            job.update(with: info)
            return job
        }
        for card in cards {
            if let index = list.firstIndex(where: { $0.id == card.jobId }) {
                list[index].update(with: card)
            }
        }
        jobList.send(list)
    }

    func handleJobEvent(_ event: Event) async {
        guard let id = event.jobID else {
            return
        }

        let isNew = job(id: id) == nil
        updateJob(id: id) { job in
            job.apply(event)
        }

        if case .jobFinished = event {
            // The report can be large: don't hold up the events behind it.
            Task {
                try? await loadReport(id: id)
            }
        } else if isNew {
            // Started by another client, such as the command line.
            try? await loadInfo(id: id)
        }
    }

    private func job(id: Job.ID) -> Job? {
        jobList.value.first(where: { $0.id == id })
    }

    /// The events don't say what the source of a job is.
    private func loadInfo(id: Job.ID) async throws {
        let infos = try await call(Methods.jobList, ListParams(limit: 20))
        guard let info = infos.first(where: { $0.jobId == id }) else {
            return
        }

        updateJob(id: id) { job in
            job.identify(with: info)
        }
    }

    private func updateJob(id: Job.ID, _ update: (inout Job) -> Void) {
        var list = jobList.value
        if let index = list.firstIndex(where: { $0.id == id }) {
            update(&list[index])
        } else {
            var job = Job(id: id)
            update(&job)
            list.insert(job, at: 0)
        }
        jobList.send(list)
    }

    private func removeJobStream(id: UUID) {
        jobList.removeStream(id: id)
    }
}

private extension Event {
    var jobID: Job.ID? {
        switch self {
        case let .jobState(event):
            event.jobId

        case let .jobStage(event):
            event.jobId

        case let .jobScanned(event):
            event.jobId

        case let .jobProgress(event):
            event.jobId

        case let .jobRetry(event):
            event.jobId

        case let .fileFailed(event):
            event.jobId

        case let .destinationUnavailable(event):
            event.jobId

        case let .preflightWarning(event):
            event.jobId

        case let .cardSafe(event):
            event.jobId

        case let .cardNotSafe(event):
            event.jobId

        case let .jobFinished(event):
            event.jobId

        case .volumeMounted, .volumeUnmounted, .verifyProgress, .verifyDone, .unrecognized:
            nil
        }
    }
}
