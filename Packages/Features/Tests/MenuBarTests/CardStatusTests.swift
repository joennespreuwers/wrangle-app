import Core
import Fixtures
import Foundation
@testable import MenuBar
import Testing
import WrangleAPI

/// People format cards because of this. Every way to get it wrong is a test.
struct CardStatusTests {
    private let mount = "/Volumes/A003"

    @Test
    func exactlyTheSameContentsAsASafeOffloadIsSafe() {
        #expect(status(jobs: [.safe], .contents(files: 12, sameContents: ["safe"])) == .safe(.safe))
    }

    @Test
    func aCardThatWasFilledAgainIsntSafe() {
        // The same card at the same path, offloaded safely before. Its contents are new.
        #expect(status(jobs: [.safe], .contents(files: 30, sameContents: [])) == .notOffloaded(files: 30))
    }

    @Test
    func nothingIsSafeBeforeTheDaemonHasLooked() {
        #expect(status(jobs: [.safe], nil) == .checking)
    }

    @Test
    func nothingIsSafeWhenTheDaemonCouldntLook() {
        #expect(status(jobs: [.safe], .failed("no space")) == .unknown("no space"))
    }

    @Test
    func theSameContentsWithoutASafeVerdictArentSafe() {
        let verified = Job.partial
        #expect(
            status(jobs: [verified], .contents(files: 12, sameContents: ["partial"]), mount: "/Volumes/OTHER")
                == .notSafe(verified)
        )
    }

    @Test
    func anOffloadThatRunsAgainIsntSafe() throws {
        var job = Job.safe
        job.apply(.jobState(EventJobState(
            jobId: "safe",
            state: .running,
            resumed: true
        )))
        #expect(status(jobs: [job], .contents(files: 12, sameContents: ["safe"])) == .active(job))
    }

    @Test
    func anUnfinishedOffloadCanGoOn() {
        #expect(
            status(jobs: [.partial], .contents(files: 12, sameContents: []), mount: "/Volumes/B002")
                == .unfinished(.partial)
        )
    }

    @Test
    func aFolderOnTheCardThatIsBeingCopiedShows() {
        let job = Job.listed("folder", source: "/Volumes/A003/XFVC/REEL_0022", state: .running)
        #expect(status(jobs: [job], .contents(files: 99, sameContents: [])) == .active(job))
        // Another card, with a name that starts the same.
        #expect(
            status(jobs: [job], .contents(files: 99, sameContents: []), mount: "/Volumes/A00")
                == .notOffloaded(files: 99)
        )
    }

    @Test
    func aFolderThatWasCopiedDoesntMakeTheCardSafe() {
        let job = Job.listed("folder", source: "/Volumes/A003/XFVC/REEL_0022", state: .finished)
        #expect(status(jobs: [job], .contents(files: 99, sameContents: [])) == .notOffloaded(files: 99))
    }

    @Test
    func aFolderCopiedSinceTheCardWasPluggedInShowsButIsntSafe() {
        let job = Job.listed("folder", source: "/Volumes/A003/Deity_20261228", state: .finished, outcome: .verified)
        func status(
            since seconds: TimeInterval,
            _ recognition: CardRecognition = .contents(files: 99, sameContents: [])
        ) -> CardStatus {
            CardStatus(
                mount: mount,
                jobs: [job],
                recognition: recognition,
                firstSeen: Date(timeIntervalSince1970: seconds)
            )
        }

        #expect(status(since: 1_797_860_000) == .partlyCopied(job))
        // The whole recorder doesn't have to fit on the drive.
        #expect(status(since: 1_797_860_000, .failed("no space")) == .partlyCopied(job))
        // That could have been another card with the same name.
        #expect(status(since: 1_797_860_100) == .notOffloaded(files: 99))
    }

    @Test
    func aPausedFolderCanGoOnUntilItWasDoneAgain() {
        let paused = Job.listed("paused", source: "/Volumes/A003/XFVC/REEL_0022", state: .paused)
        let again = Job.listed("again", source: "/Volumes/A003/XFVC/REEL_0022", state: .finished)
        let other = Job.listed("other", source: "/Volumes/A003/DCIM", state: .finished)
        let whole = Job.listed("whole", source: "/Volumes/A003", state: .finished)
        let contents = CardRecognition.contents(files: 99, sameContents: [])

        #expect(status(jobs: [other, paused], contents) == .unfinished(paused))
        #expect(status(jobs: [again, paused], contents) == .notOffloaded(files: 99))
        #expect(status(jobs: [whole, paused], contents) == .notOffloaded(files: 99))
    }

    private func status(jobs: [Job], _ recognition: CardRecognition?, mount: String? = nil) -> CardStatus {
        CardStatus(
            mount: mount ?? self.mount,
            jobs: jobs,
            recognition: recognition
        )
    }
}

private extension Job {
    static func listed(_ id: String, source: String, state: JobState, outcome: Outcome? = nil) -> Self {
        var job = Self(id: id)
        job.update(
            with: JobInfo(
                jobId: id,
                source: source,
                state: state,
                createdUnix: 1_797_860_042,
                outcome: outcome
            )
        )
        return job
    }
}
