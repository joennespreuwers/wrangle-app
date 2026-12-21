import Core
import Foundation
import Observation
import WrangleAPI

@Observable
@MainActor
final class JobDetailModel {
    var errorMessage: String?
    var isConfirmingCancel = false
    /// The new locations that the user is filling in, for a card or drive that came back at another path.
    var relocation: Relocation?

    private(set) var job: Job?
    private(set) var isBusy = false

    private let jobID: Job.ID
    private let jobStore: JobStore
    private let fileViewer: FileViewer

    nonisolated init(
        jobID: Job.ID,
        jobStore: JobStore,
        fileViewer: FileViewer
    ) {
        self.jobID = jobID
        self.jobStore = jobStore
        self.fileViewer = fileViewer
    }

    func follow() async {
        for await jobs in await jobStore.jobs() {
            job = jobs.first(where: { $0.id == jobID })
        }
    }

    /// A job of an earlier session comes without its report.
    func loadReport() async {
        guard let job, !job.isActive, job.report == nil else {
            return
        }

        try? await jobStore.loadReport(id: jobID)
    }

    // MARK: - Intents

    func pause() async {
        await perform { [jobID, jobStore] in
            try await jobStore.pause(id: jobID)
        }
    }

    func resume() async {
        await perform { [jobID, jobStore] in
            try await jobStore.resume(ResumeParams(jobId: jobID))
        }
    }

    func cancel() async {
        await perform { [jobID, jobStore] in
            try await jobStore.cancel(id: jobID)
        }
    }

    func startRelocation() {
        guard let job else {
            return
        }

        relocation = Relocation(job: job)
    }

    func resumeRelocated() async {
        guard let params = relocation?.resumeParams(jobID: jobID) else {
            return
        }

        relocation = nil
        await perform { [jobStore] in
            try await jobStore.resume(params)
        }
    }

    func reveal(_ paths: [String]) {
        fileViewer.reveal(paths)
    }

    func open(_ path: String) {
        fileViewer.open(path)
    }

    /// Shows an error, because every one of these can be refused by the daemon.
    private func perform(_ action: @Sendable () async throws -> Void) async {
        guard !isBusy else {
            return
        }

        isBusy = true
        defer {
            isBusy = false
        }

        do {
            try await action()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
