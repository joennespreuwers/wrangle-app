import Core
import Fixtures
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

    private func status(jobs: [Job], _ recognition: CardRecognition?, mount: String? = nil) -> CardStatus {
        CardStatus(
            mount: mount ?? self.mount,
            jobs: jobs,
            recognition: recognition
        )
    }
}
