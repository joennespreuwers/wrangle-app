import Core
import Fixtures
@testable import JobDetail
import Testing
import WrangleAPI

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct JobDetailFeatureTests {
    @Test
    func followsItsOwnJob() async {
        let jobStore = MockJobStore(jobs: [.safe, .running])
        let model = JobDetailFeature.Factory.preview(jobStore: jobStore).make(jobID: Job.running.id).model
        let follow = Task {
            await model.follow()
        }
        while model.job == nil {
            await Task.yield()
        }
        #expect(model.job == .running)

        await jobStore.apply(.jobState(EventJobState(jobId: "running", state: .paused)), to: "running")
        while model.job?.state != .paused {
            await Task.yield()
        }

        #expect(model.job?.canResume == true)
        follow.cancel()
    }

    @Test
    func resumesFromTheNewLocations() async {
        let jobStore = MockJobStore(jobs: [.partial])
        let model = JobDetailFeature.Factory.preview(jobStore: jobStore).make(jobID: Job.partial.id).model
        let follow = Task {
            await model.follow()
        }
        while model.job == nil {
            await Task.yield()
        }

        model.startRelocation()
        #expect(model.relocation?.originalRoots == ["/Volumes/SHUTTLE_1/B002", "/Volumes/RAID_01/B002"])
        #expect(model.relocation?.hasChanges == false)
        model.relocation?.source = "/Volumes/NO NAME 1"
        model.relocation?.destinations[1] = "/Volumes/RAID_01 1"
        await model.resumeRelocated()

        #expect(model.relocation == nil)
        #expect(
            await jobStore.resumptions == [
                ResumeParams(
                    jobId: "partial",
                    source: "/Volumes/NO NAME 1",
                    movedDestinations: [MovedDestination(destination: 1, path: "/Volumes/RAID_01 1")]
                )
            ]
        )
        follow.cancel()
    }

    @Test
    func aLostDriveIsNamedOnce() throws {
        var job = Job(id: "job")
        job.apply(.destinationUnavailable(EventDestinationUnavailable(
            jobId: "job",
            destination: 1,
            reason: "/Volumes/SSD_2/A001: write error: Input/output error (os error 5)"
        )))
        let issue = try #require(job.issues.first)

        #expect(
            issue.text(roots: ["/Volumes/SSD_1/A001", "/Volumes/SSD_2/A001"]) == """
            /Volumes/SSD_2/A001 dropped out: the drive was disconnected or stopped responding. The other destinations \
            continue.
            """
        )
        #expect(issue.text(roots: []).hasPrefix("Destination 2 dropped out: "))
    }

    @Test
    func showsWhyTheEngineRefuses() async {
        let jobStore = MockJobStore(changeError: .refused(code: -32_005, message: "the job was cancelled"))
        let model = JobDetailFeature.Factory.preview(jobStore: jobStore).make(jobID: Job.running.id).model

        await model.resume()

        #expect(model.errorMessage == "The job was cancelled")
        #expect(!model.isBusy)
    }
}
