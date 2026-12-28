import Core
import Fixtures
@testable import Root
import Testing
import WrangleAPI

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct RootFeatureTests {
    @Test
    func selectingAJobShowsItsDetail() {
        let model = RootFeature.Factory.preview().make().model
        #expect(model.jobDetail == nil)

        model.selection = .job("safe")
        let first = model.jobDetail
        model.selection = .job("running")

        #expect(first != nil)
        #expect(model.jobDetail != nil)
        #expect(model.jobDetail != first)
    }

    @Test
    func announcesAJobThatEndsWhileTheAppRuns() async {
        let jobStore = MockJobStore(jobs: [.safe, .running])
        let recorder = AnnouncementRecorder()
        let model = RootFeature.Factory
            .preview(jobStore: jobStore, announce: { await recorder.record($0) })
            .make()
            .model
        model.start()
        while model.jobs.isEmpty {
            await Task.yield()
        }
        // The job that was already done isn't news.
        #expect(await recorder.announcements.isEmpty)

        await jobStore.apply(.cardSafe(EventCardSafe(jobId: "running", verdict: .passed)), to: "running")
        await jobStore.apply(.jobState(EventJobState(jobId: "running", state: .finished)), to: "running")
        while await recorder.announcements.isEmpty {
            await Task.yield()
        }

        #expect(await recorder.announcements.map(\.title) == ["A004 is safe to format"])
    }

    @Test
    func onlyOffloadsThatLookTheSameShowTheirSeconds() {
        let jobs = [
            Job.listed("first", card: "A001", at: 1_797_860_042),
            Job.listed("second", card: "A001", at: 1_797_860_055),
            Job.listed("later", card: "A001", at: 1_797_863_642),
            Job.listed("other", card: "B001", at: 1_797_860_042)
        ]

        #expect(jobs.lookalikes == ["first", "second"])
    }

    @Test
    func neverCallsAVerifiedJobSafeWithoutTheVerdict() {
        let running = Job.running
        var finished = running
        finished.apply(.cardNotSafe(EventCardNotSafe(jobId: "running", verdict: .failed)))
        finished.apply(.jobState(EventJobState(jobId: "running", state: .finished)))
        finished.apply(
            .jobFinished(EventJobFinished(
                jobId: "running",
                state: .finished,
                outcome: .verified,
                exitCode: 0
            ))
        )

        #expect(JobAnnouncement(from: running, to: finished)?.title == "A004 isn’t safe to format")
    }
}

private actor AnnouncementRecorder {
    private(set) var announcements = [JobAnnouncement]()

    func record(_ announcement: JobAnnouncement) {
        announcements.append(announcement)
    }
}

private extension Job {
    static func listed(_ id: String, card: String, at createdUnix: Int64) -> Self {
        var job = Self(id: id)
        job.update(
            with: JobInfo(
                jobId: id,
                source: "/Volumes/\(card)",
                state: .finished,
                createdUnix: createdUnix
            )
        )
        return job
    }
}
