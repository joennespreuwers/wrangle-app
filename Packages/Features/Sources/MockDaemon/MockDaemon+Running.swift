import Foundation
import WrangleAPI

extension MockDaemon {
    func run(_ id: String, isResumed: Bool) {
        Task.detached { [self] in
            guard let job = try? job(id) else {
                return
            }

            prepare(job, isResumed: isResumed)
            if let refusal = refusal(source: job.detail.source, roots: job.roots) {
                refuse(
                    id,
                    refusal,
                    isResumed: isResumed
                )
                return
            }

            enter(
                id,
                .running,
                isResumed: isResumed
            )
            await copyAndVerify(
                id,
                job: job,
                losesFlakyDrive: !isResumed
            )
        }
    }

    private func prepare(_ job: MockJob, isResumed: Bool) {
        let id = job.detail.jobId
        enter(
            id,
            .preparing,
            isResumed: isResumed
        )
        emit(.jobStage(EventJobStage(jobId: id, stage: .scan)))
        emit(
            .jobScanned(
                EventJobScanned(
                    jobId: id,
                    files: UInt64(job.clips.count),
                    bytes: job.totalBytes,
                    ignored: 3
                )
            )
        )
        emit(.jobStage(EventJobStage(jobId: id, stage: .preflight)))
        for warning in warnings(roots: job.roots) {
            emit(.preflightWarning(EventPreflightWarning(jobId: id, warning: warning)))
        }
    }

    private func refuse(
        _ id: String,
        _ refusal: Refusal,
        isResumed: Bool
    ) {
        update(id) { job in
            job.detail.state = .refused
            job.detail.refusal = refusal
        }
        emit(.jobState(EventJobState(
            jobId: id,
            state: .refused,
            resumed: isResumed,
            refusal: refusal
        )))
        emit(.jobFinished(EventJobFinished(
            jobId: id,
            state: .refused,
            exitCode: 4
        )))
    }

    private func stop(
        _ id: String,
        command: MockJob.Command,
        lost: Set<Int>
    ) {
        switch command {
        case .pause:
            finish(
                id,
                state: .paused,
                outcome: .paused,
                lost: lost
            )

        case .cancel:
            finish(
                id,
                state: .cancelled,
                outcome: .cancelled,
                lost: lost
            )
        }
    }

    private func loseFlakyDrives(of job: MockJob, id: String) -> Set<Int> {
        let flaky = job.roots.indices.filter({ job.roots[$0].contains("FLAKY") })
        for index in flaky {
            let loss = EventDestinationUnavailable(
                jobId: id,
                destination: UInt32(index),
                reason: "Device not configured (os error 6)"
            )
            emit(.destinationUnavailable(loss))
        }
        return Set(flaky)
    }

    /// - Parameter losesFlakyDrive: A drive called "FLAKY…" drops out halfway through the first run.
    func copyAndVerify(
        _ id: String,
        job: MockJob,
        losesFlakyDrive: Bool
    ) async {
        var lost = Set<Int>()
        let stages: [Stage] = job.mode == .inline ? [.copy] : [.copy, .verify]
        for stage in stages {
            emit(.jobStage(EventJobStage(jobId: id, stage: stage)))
            for step in 1 ... pace.steps {
                try? await Task.sleep(for: pace.step)

                if let command = (try? self.job(id))?.command {
                    stop(
                        id,
                        command: command,
                        lost: lost
                    )
                    return
                }

                if losesFlakyDrive, stage == .copy, step == pace.steps / 2 {
                    lost = loseFlakyDrives(of: job, id: id)
                }
                report(
                    id,
                    stage: stage,
                    step: step,
                    total: job.totalBytes
                )
            }
        }

        if job.mode == .inline {
            finish(
                id,
                state: .finished,
                outcome: .copiedUnverified,
                lost: lost
            )
        } else {
            finish(
                id,
                state: .finished,
                outcome: lost.isEmpty ? .verified : .partial,
                lost: lost
            )
        }
    }

    func report(
        _ id: String,
        stage: Stage,
        step: Int,
        total: UInt64
    ) {
        let speed = 742_000_000 + Double(step % 7) * 9_000_000
        let done = total / UInt64(pace.steps) * UInt64(step)
        let progress = Progress(
            stage: stage,
            doneBytes: done,
            totalBytes: total,
            bytesPerSec: speed,
            etaSecs: Double(total - done) / speed
        )
        update(id, { $0.detail.progress = progress })
        emit(.jobProgress(EventJobProgress(jobId: id, progress: progress)))
    }

    func finish(
        _ id: String,
        state: JobState,
        outcome: Outcome,
        lost: Set<Int>
    ) {
        guard let report = try? job(id).makeReport(outcome: outcome, lost: lost) else {
            return
        }

        let exitCode: Int32 = switch outcome {
        case .verified, .copiedUnverified:
            0

        case .partial:
            2

        default:
            5
        }
        update(id) { job in
            job.command = nil
            job.detail.state = state
            job.detail.progress = nil
            job.detail.report = report
            job.detail.exitCode = exitCode
            job.detail.reportsWritten = job.roots.map({ ReportWritten(path: "\($0)/../_reports/\(id).txt") })
        }

        if report.safeToFormat.safe {
            emit(.cardSafe(EventCardSafe(jobId: id, verdict: report.safeToFormat)))
        } else {
            emit(.cardNotSafe(EventCardNotSafe(jobId: id, verdict: report.safeToFormat)))
        }
        emit(.jobState(EventJobState(
            jobId: id,
            state: state,
            resumed: false
        )))
        emit(.jobFinished(EventJobFinished(
            jobId: id,
            state: state,
            outcome: outcome,
            exitCode: exitCode
        )))
    }

    func enter(
        _ id: String,
        _ state: JobState,
        isResumed: Bool = false
    ) {
        update(id, { $0.detail.state = state })
        emit(.jobState(EventJobState(
            jobId: id,
            state: state,
            resumed: isResumed
        )))
    }

    func update(_ id: String, _ change: (inout MockJob) -> Void) {
        world.withLock { world in
            guard let index = world.jobs.firstIndex(where: { $0.detail.jobId == id }) else {
                return
            }

            change(&world.jobs[index])
        }
    }
}

extension MockJob {
    var isRunning: Bool {
        [.preparing, .running, .pausing].contains(detail.state)
    }
}
