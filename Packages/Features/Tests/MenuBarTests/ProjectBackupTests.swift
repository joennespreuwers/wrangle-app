import Core
import Fixtures
import Foundation
@testable import MenuBar
import Testing
import WrangleAPI

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct ProjectBackupTests {
    private let route = ProjectBackup.Route(
        project: Project(folder: "2026/Launch"),
        working: [Drive].mocks[2],
        backups: [[Drive].mocks[3]]
    )
    private let work = "/Volumes/SHUTTLE_1/2026/Launch"
    private let copy = "/Volumes/RAID_01/2026/Launch"

    @Test
    func copiesEveryFolderThatIsntVerifiedYet() async {
        let volumes = MockVolumeAccess(files: [work: .project])
        let jobStore = CopyingJobStore(volumes: volumes)
        let backup = ProjectBackup(jobStore: jobStore, volumeAccess: volumes)
        await backup.check(route)
        #expect(backup.state == .checked(missing: ["audio/Boom", "rushes/A001"], total: 2))

        var started = [Job.ID]()
        await backup.run(route) { started.append($0) }

        #expect(backup.state == .checked(missing: [], total: 2))
        #expect(backup.problems.isEmpty)
        #expect(started.count == 2)
        let request = await jobStore.requests.last
        #expect(request?.source == "\(work)/rushes/A001")
        #expect(request?.destinations == [.path("/Volumes/RAID_01")])
        #expect(request?.path == "2026/Launch/rushes")
        #expect(request?.cardName == "A001")
        #expect(request?.copies == 1)

        // Nothing is left to do.
        await backup.run(route) { started.append($0) }
        #expect(started.count == 2)
    }

    @Test
    func aFileThatIsGoneFromTheBackupMakesTheFolderMissing() async {
        let volumes = MockVolumeAccess(files: [work: .project])
        let backup = ProjectBackup(jobStore: CopyingJobStore(volumes: volumes), volumeAccess: volumes)
        await backup.run(route) { _ in }

        await volumes.setFiles(FolderFiles([:]), in: "\(copy)/rushes/A001")
        await backup.check(route)

        #expect(backup.state == .checked(missing: ["rushes/A001"], total: 2))
    }

    @Test
    func aClipThatWasAddedSinceMakesTheFolderMissing() async {
        let volumes = MockVolumeAccess(files: [work: .project])
        let backup = ProjectBackup(jobStore: CopyingJobStore(volumes: volumes), volumeAccess: volumes)
        await backup.run(route) { _ in }

        await volumes.setFiles(
            FolderFiles(FolderFiles.project.sizes.merging(["rushes/A001/C2.MOV": 9], uniquingKeysWith: { $1 })),
            in: work
        )
        await backup.check(route)

        #expect(backup.state == .checked(missing: ["rushes/A001"], total: 2))
    }

    @Test
    func aCopyThatTheDaemonDoesntCountIsAProblem() async {
        let volumes = MockVolumeAccess(files: [work: .project])
        let backup = ProjectBackup(
            jobStore: CopyingJobStore(volumes: volumes, isSafe: false),
            volumeAccess: volumes
        )

        await backup.run(route) { _ in }

        // The files are there, but it's the same physical drive.
        #expect(backup.state == .checked(missing: ["audio/Boom", "rushes/A001"], total: 2))
        #expect(backup.problems.count == 2)
        #expect(backup.problems.first?.contains("same physical device") == true)
    }

    @Test
    func aProjectThatIsntThereIsNeverBackedUp() async {
        let volumes = MockVolumeAccess()
        let backup = ProjectBackup(jobStore: CopyingJobStore(volumes: volumes), volumeAccess: volumes)
        await backup.run(route) { _ in Issue.record("Nothing to copy") }
        #expect(backup.state == .notFound)
        #expect(!backup.isRunning)
    }
}

private extension FolderFiles {
    static let project = Self([
        "rushes/A001/ascmhl/0001.mhl": 1,
        "rushes/A001/C1.MOV": 100,
        "audio/Boom/ascmhl/0001.mhl": 1,
        "audio/Boom/a.wav": 50
    ])
}

/// Copies at once, and gives the verdict that a test asks for.
private actor CopyingJobStore: JobStore {
    private(set) var requests = [OffloadRequest]()
    private var values = [Job]()
    private let volumes: MockVolumeAccess
    private let isSafe: Bool

    init(volumes: MockVolumeAccess, isSafe: Bool = true) {
        self.volumes = volumes
        self.isSafe = isSafe
    }

    func jobs() -> AsyncStream<[Job]> {
        let (stream, continuation) = AsyncStream.makeStream(of: [Job].self)
        continuation.yield(values)
        return stream
    }

    func plan(_: OffloadRequest) -> Plan {
        .mock
    }

    func start(_ request: OffloadRequest) async -> Job.ID {
        requests.append(request)
        let id = "job\(requests.count)"
        let project = "/Volumes/SHUTTLE_1/2026/Launch"
        let files = await volumes.files(in: project)?
            .subfolder(String(request.source.dropFirst(project.count + 1))) ?? FolderFiles([:])
        let root = "/Volumes/RAID_01/\(request.path ?? "")/\(request.cardName ?? "")"
        await volumes.setFiles(files, in: root)
        values.insert(.copied(id: id, source: request.source, root: root, files: files, isSafe: isSafe), at: 0)
        return id
    }

    func loadReport(id _: Job.ID) {}
    func pause(id _: Job.ID) {}
    func resume(_: ResumeParams) {}
    func cancel(id _: Job.ID) {}
}

private extension Job {
    static func copied(
        id: String,
        source: String,
        root: String,
        files: FolderFiles,
        isSafe: Bool
    ) -> Self {
        let hash = Digest(algo: .xxh64, bytes: "6b6c743e3a3ac877")
        let report = JobReport(
            jobId: id,
            wrangleVersion: "0.4.0",
            source: source,
            mode: .sourceDest,
            algos: [.xxh64],
            outcome: .verified,
            safeToFormat: SafeToFormat(
                safe: isSafe,
                required: 1,
                countedCopies: isSafe ? 1 : 0,
                reasons: isSafe ? [] : ["destination 1 is on the same physical device as the source: not a backup"],
                countedOnSignOff: []
            ),
            sourceHistories: [],
            createdUnix: 0,
            finishedUnix: 1,
            tokens: [:],
            totalBytes: 0,
            files: files.sizes.map { path, size in
                FileResult(
                    path: path,
                    size: size,
                    sourceHash: hash,
                    otherHashes: [],
                    destinations: [DestFile(status: .verified, hash: hash, alreadyPresent: false)]
                )
            },
            destinations: [
                DestinationResult(
                    root: root,
                    state: .active,
                    syncMethod: .fullFsync,
                    mhl: ["ascmhl/0002.mhl"],
                    devices: [],
                    bytesWritten: 0,
                    verifiedFiles: files.sizes.count,
                    failedFiles: 0
                )
            ],
            ignored: [],
            symlinks: [],
            warnings: [],
            cacheBypass: [.noCache],
            timings: Timings(copy: 510, verify: 330)
        )
        var job = Self(id: id)
        job.update(with: JobDetail(
            jobId: id,
            source: source,
            state: .finished,
            createdUnix: 0,
            report: report,
            reportsWritten: [],
            notes: []
        ))
        return job
    }
}
