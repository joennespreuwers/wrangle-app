@testable import Core
import Foundation
import Testing
import WrangleAPI

/// Applies recordings of a real daemon, from the wrangle repository.
struct JobTests {
    @Test
    func aCleanRunEndsWithTheDaemonsVerdict() throws {
        let recording = try Recording(named: "clean")
        var job = recording.job

        #expect(job.state == .finished)
        #expect(job.outcome == .verified)
        #expect(job.scan == JobScan(
            files: 3,
            bytes: 150_000,
            ignored: 0
        ))
        #expect(job.warnings.count == 3)
        // Every file matches, but both copies are on the card's own disk.
        #expect(job.verdict?.safe == false)
        #expect(!job.isSafeToFormat)

        try job.update(with: #require(recording.detail))

        #expect(job.title == "A001")
        #expect(job.report?.files.count == 3)
        #expect(!job.isSafeToFormat)
        #expect(!job.canResume)
    }

    @Test
    func aFailedFileIsAnIssue() throws {
        let job = try Recording(named: "failed_file").job

        #expect(job.outcome == .failed)
        #expect(job.issues.contains(where: { $0.kind == .fileFailed }))
        #expect(!job.isSafeToFormat)
        #expect(job.canResume)
    }

    @Test
    func resumingClearsTheVerdictOfThePausedRun() throws {
        let recording = try Recording(named: "paused_resumed")
        var job = Job(id: recording.jobID)
        var sawVerdictWhilePaused = false
        for event in recording.events {
            job.apply(event)
            if job.state == .paused, job.verdict != nil {
                sawVerdictWhilePaused = true
            }
            if case let .jobState(change) = event, change.resumed, job.isActive {
                #expect(job.verdict == nil)
            }
        }

        #expect(sawVerdictWhilePaused)
        #expect(job.state == .finished)
    }

    @Test
    func aSafeVerdictOnlyCountsOnceTheRunHasEnded() {
        var job = Job(id: "job")
        job.apply(.jobState(EventJobState(jobId: "job", state: .running)))
        job.apply(.cardSafe(EventCardSafe(jobId: "job", verdict: .passed)))
        #expect(!job.isSafeToFormat)

        job.apply(.jobState(EventJobState(jobId: "job", state: .finished)))
        #expect(job.isSafeToFormat)

        job.apply(.jobState(EventJobState(
            jobId: "job",
            state: .preparing,
            resumed: true
        )))
        #expect(!job.isSafeToFormat)
        #expect(job.verdict == nil)
    }

    @Test(arguments: [
        ("/Volumes/A001", true),
        ("/Volumes/A001/", true),
        ("/Volumes/RECORDER/Deity_20261228", false)
    ])
    func aFolderOnACardNeverMakesItSafe(source: String, isWholeCard: Bool) {
        var job = Job(id: "a")
        job.update(with: JobInfo(
            jobId: "a",
            source: source,
            state: .running,
            createdUnix: 0
        ))
        job.apply(.cardSafe(EventCardSafe(jobId: "a", verdict: .passed)))
        #expect(!job.isSafeToFormat && !job.isFolderCopied)
        job.apply(.jobFinished(EventJobFinished(jobId: "a", state: .finished, outcome: .verified, exitCode: 0)))

        #expect(job.isSafeToFormat == isWholeCard)
        #expect(job.isFolderCopied == !isWholeCard)
    }

    @Test
    func theReportOfAnEarlierRunGivesNoVerdictForARunningJob() throws {
        var detail = try #require(try Recording(named: "clean").detail)
        detail.state = .running
        detail.report?.safeToFormat = .passed
        var job = Job(id: detail.jobId)

        job.update(with: detail)

        #expect(job.verdict == nil)
        #expect(!job.isSafeToFormat)
    }

    @Test
    func theCardListAddsTheVerdictOfItsLatestJobOnly() {
        let card = CardSummary(
            fingerprint: "card",
            source: "/Volumes/A001",
            jobId: "latest",
            phase: "done",
            createdUnix: 0,
            jobs: ["latest", "earlier"],
            safeToFormat: .passed
        )
        var latest = Job(id: "latest")
        latest.apply(.jobState(EventJobState(jobId: "latest", state: .finished)))
        var earlier = Job(id: "earlier")
        earlier.apply(.jobState(EventJobState(jobId: "earlier", state: .finished)))

        latest.update(with: card)
        earlier.update(with: card)

        #expect(latest.isSafeToFormat)
        #expect(!earlier.isSafeToFormat)
    }

    @Test
    func unknownEventsAreIgnored() {
        var job = Job(id: "job")
        let before = job

        job.apply(.unrecognized("job.sparkles"))

        #expect(job == before)
    }
}

private extension SafeToFormat {
    static let passed = Self(
        safe: true,
        required: 2,
        countedCopies: 2,
        reasons: [],
        countedOnSignOff: []
    )
}
