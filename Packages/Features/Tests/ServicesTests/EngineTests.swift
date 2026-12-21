import Core
import Foundation
import MockDaemon
@testable import Services
import Testing
import WrangleAPI

/// Runs the engine against a mock daemon on a real socket.
@Suite(.timeLimit(.minutes(1)))
struct EngineTests {
    @Test
    func connectsAndLoadsEverything() async throws {
        let setup = try await Setup()

        #expect(await setup.engine.engineStates().contains(where: \.isConnected))
        #expect(await setup.engine.jobs().contains(where: { $0.count == 2 }))
        #expect(await setup.engine.drives().contains(where: { $0.count == 6 }))
        #expect(await setup.engine.presets().contains(where: { $0.map(\.name) == ["Feature"] }))
        // The verdict of an earlier job comes from the card list.
        let jobs = await setup.engine.jobs().first(where: { !$0.isEmpty })
        #expect(jobs?.first(where: { $0.title == "A003" })?.isSafeToFormat == true)
        #expect(jobs?.first(where: { $0.title == "B002" })?.isSafeToFormat == false)

        await setup.end()
    }

    @Test
    func followsAnOffloadToItsReport() async throws {
        let setup = try await Setup()
        await setup.waitUntilConnected()

        let id = try await setup.engine.start(.toTwoDrives)
        let finished = await setup.job(id, where: { $0.report != nil })

        #expect(finished?.isSafeToFormat == true)
        #expect(finished?.source == "/Volumes/A004")
        await setup.end()
    }

    @Test
    func aCardHasItsNameFromTheStart() async throws {
        let setup = try await Setup(pace: MockPace(steps: 200, step: .milliseconds(10)))
        await setup.waitUntilConnected()
        var request = OffloadRequest.toTwoDrives
        request.source = "/Volumes/Untitled"
        request.cardName = "B003"

        let id = try await setup.engine.start(request)

        let job = await setup.job(id, where: \.isActive)
        #expect(job?.report == nil)
        #expect(job?.title == "B003")
        await setup.end()
    }

    @Test
    func aLostDriveMakesTheJobPartialAndResumable() async throws {
        let setup = try await Setup()
        await setup.waitUntilConnected()

        let request = OffloadRequest(
            source: "/Volumes/A004",
            destinations: [.path("/Volumes/SHUTTLE_1"), .path("/Volumes/FLAKY_SSD")]
        )
        let id = try await setup.engine.start(request)
        let partial = await setup.job(id, where: { $0.report != nil })
        #expect(partial?.outcome == .partial)
        #expect(partial?.isSafeToFormat == false)
        #expect(partial?.issues.map(\.kind) == [.destinationLost])
        #expect(partial?.canResume == true)

        try await setup.engine.resume(ResumeParams(jobId: id))
        #expect(await setup.job(id, where: \.isSafeToFormat) != nil)
        await setup.end()
    }

    @Test
    func pausesARunningJob() async throws {
        let setup = try await Setup(pace: MockPace(steps: 200, step: .milliseconds(10)))
        await setup.waitUntilConnected()
        let id = try await setup.engine.start(.toTwoDrives)
        _ = await setup.job(id, where: { $0.progress != nil })

        try await setup.engine.pause(id: id)

        let paused = await setup.job(id, where: { $0.state == .paused })
        #expect(paused?.canResume == true)
        await setup.end()
    }

    @Test
    func reportsWhatTheDaemonRefuses() async throws {
        let setup = try await Setup()
        await setup.waitUntilConnected()

        await #expect(throws: EngineError.refused(code: -32_002, message: "no destination")) {
            try await setup.engine.plan(OffloadRequest(source: "/Volumes/A004"))
        }
        await setup.end()
    }

    @Test
    func reconnectsWhenTheDaemonComesBack() async throws {
        let setup = try await Setup()
        await setup.waitUntilConnected()

        setup.daemon.stop()
        #expect(await setup.engine.engineStates().contains(where: { !$0.isConnected }))

        let replacement = try MockDaemon(dataDirectory: setup.directory, pace: .test)
        replacement.start()
        await setup.engine.reconnect()
        #expect(await setup.engine.engineStates().contains(where: \.isConnected))
        await setup.engine.stop()
        replacement.stop()
    }

    @Test
    func saysSoWhenThereIsNoDaemon() async throws {
        let directory = try URL.temporaryTestDirectory()
        let engine = Engine(
            dataDirectory: directory,
            launcher: DaemonLauncher(candidates: []),
            bundledVersion: nil,
            client: "tests"
        )
        await engine.start()

        #expect(await engine.engineStates().contains(where: { $0 == .unavailable(.notInstalled) }))
        await #expect(throws: EngineError.notConnected) {
            try await engine.start(.toTwoDrives)
        }
        await engine.stop()
    }

    @Test
    func startsTheDaemonInASessionOfItsOwn() async throws {
        let directory = try URL.temporaryTestDirectory()
        let executable = Bundle(for: BundleToken.self)
            .bundleURL
            .deletingLastPathComponent()
            .appending(path: "mock-wrangled")
        let engine = Engine(
            dataDirectory: directory,
            launcher: DaemonLauncher(candidates: [URL(filePath: "/nonexistent/wrangled"), executable]),
            bundledVersion: nil,
            client: "tests"
        )

        await engine.start()
        _ = await engine.engineStates().first(where: \.isConnected)

        let processID = try await pid_t(engine.call(Methods.daemonStatus, Empty()).pid)
        // The leader of its own session, so nothing that ends the app ends the daemon.
        #expect(getsid(processID) == processID)
        #expect(FileManager.default.fileExists(atPath: directory.appending(path: "wrangled.log").path))
        await engine.stop()

        // Logging out sends SIGTERM, and the daemon then pauses its offloads. So it has to arrive.
        kill(processID, SIGTERM)
        let deadline = ContinuousClock.now + .seconds(5)
        while kill(processID, 0) == 0, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(kill(processID, 0) == -1)
        kill(processID, SIGKILL)
        try FileManager.default.removeItem(at: directory)
    }

    @Test
    func checksAFolder() async throws {
        let setup = try await Setup()
        await setup.waitUntilConnected()

        let id = try await setup.engine.startCheck(path: "/Volumes/FLAKY_SSD/A001")

        let checks = await setup.engine.checks().first(where: { $0.first?.state == .mismatch })
        #expect(checks?.first?.taskId == id)
        #expect(checks?.first?.result?.missing.count == 1)
        await setup.end()
    }
}

private final class BundleToken {}

private struct Setup {
    let directory: URL
    let daemon: MockDaemon
    let engine: Engine

    init(pace: MockPace = .test) async throws {
        self.directory = try URL.temporaryTestDirectory()
        self.daemon = try MockDaemon(dataDirectory: directory, pace: pace)
        self.engine = Engine(
            dataDirectory: directory,
            launcher: DaemonLauncher(candidates: []),
            bundledVersion: nil,
            client: "tests"
        )
        daemon.start()
        await engine.start()
    }

    func waitUntilConnected() async {
        _ = await engine.engineStates().first(where: \.isConnected)
    }

    func job(_ id: Job.ID, where isMatch: @Sendable (Job) -> Bool) async -> Job? {
        for await jobs in await engine.jobs() {
            if let job = jobs.first(where: { $0.id == id }), isMatch(job) {
                return job
            }
        }
        return nil
    }

    func end() async {
        await engine.stop()
        daemon.stop()
        try? FileManager.default.removeItem(at: directory)
    }
}

private extension OffloadRequest {
    static let toTwoDrives = Self(
        source: "/Volumes/A004",
        destinations: [.path("/Volumes/SHUTTLE_1"), .path("/Volumes/RAID_01")]
    )
}

private extension URL {
    /// Short, because the path of a socket has at most 103 bytes.
    static func temporaryTestDirectory() throws -> URL {
        let directory = URL(filePath: "/tmp/wrangle-\(UUID().uuidString.prefix(8))", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
}
