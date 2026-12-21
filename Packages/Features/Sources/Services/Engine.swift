import Core
import Foundation
import WrangleAPI

/// The app's side of `wrangled`: keeps a connection open, starts the daemon when needed, and turns its events into the
/// streams that features follow.
///
/// The daemon owns all state. After a reconnect, everything is loaded from it again.
actor Engine {
    let dataDirectory: URL

    var engineState = Broadcaster(EngineState.connecting)
    var driveList = Broadcaster([Drive]())
    var presetList = Broadcaster([PresetInfo]())
    var checkList = Broadcaster([VerifyTask]())
    var jobList = Broadcaster([Job]())

    private let launcher: DaemonLauncher
    private let bundledVersion: String?
    private let client: String

    private var connection: DaemonConnection?
    private var lastSequence: UInt64?
    private var runTask: Task<Void, Never>?
    private var pause: Task<Void, Never>?

    /// - Parameter bundledVersion: The version of the daemon inside the app. An older one that's idle is replaced.
    init(
        dataDirectory: URL,
        launcher: DaemonLauncher,
        bundledVersion: String?,
        client: String
    ) {
        self.dataDirectory = dataDirectory
        self.launcher = launcher
        self.bundledVersion = bundledVersion
        self.client = client
    }

    /// Connects, and keeps reconnecting until ``stop()``.
    func start() {
        guard runTask == nil else {
            return
        }

        runTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.runConnection()
                await self?.waitBeforeRetry()
            }
        }
    }

    func stop() async {
        runTask?.cancel()
        runTask = nil
        pause?.cancel()
        await connection?.close()
    }

    /// Ends the wait for the next attempt.
    func retryNow() {
        pause?.cancel()
    }

    // MARK: - Calls

    /// For calls that the daemon answers at once.
    func call<Params, Result>(_ method: APIMethod<Params, Result>, _ params: Params) async throws -> Result {
        guard let connection else {
            throw EngineError.notConnected
        }

        return try await connection.call(method, params)
    }

    /// For calls that can take long. They get their own connection, so they never delay a pause or a cancel.
    func callSeparately<Params, Result>(
        _ method: APIMethod<Params, Result>,
        _ params: Params
    ) async throws -> Result {
        guard connection != nil else {
            throw EngineError.notConnected
        }

        let (separate, _) = try await openConnection()
        do {
            let result = try await separate.call(method, params)
            await separate.close()
            return result
        } catch {
            await separate.close()
            throw error
        }
    }

    private func openConnection() async throws -> (DaemonConnection, Hello) {
        try await DaemonConnection.open(
            socketPath: DaemonEndpoint.socketPath(dataDirectory: dataDirectory),
            client: client
        )
    }

    // MARK: - Connection

    /// Connects once, and returns when that connection ends.
    private func runConnection() async {
        do {
            let (newConnection, hello) = try await connectOrLaunch()
            connection = newConnection
            engineState.send(
                .connected(
                    EngineInfo(
                        version: hello.daemonVersion,
                        apiVersion: hello.apiVersion,
                        dataDirectory: hello.dataDir
                    )
                )
            )

            let subscription = try await newConnection.call(Methods.subscribe, SubscribeParams(sinceSeq: lastSequence))
            try await loadEverything(missedEvents: subscription.missed)

            let reports = Task {
                await loadRecentReports()
            }
            for await event in newConnection.events {
                await handle(event)
            }
            reports.cancel()
            engineState.send(.connecting)
        } catch is CancellationError {
            engineState.send(.connecting)
        } catch {
            engineState.send(.unavailable(EngineFailure(error)))
        }

        await connection?.close()
        connection = nil
    }

    private func waitBeforeRetry() async {
        // An ended connection is replaced at once. A failure isn't likely to go away by itself.
        let delay = if case .unavailable = engineState.value {
            Duration.seconds(3)
        } else {
            Duration.milliseconds(200)
        }
        let wait = Task {
            _ = try? await Task.sleep(for: delay)
        }
        pause = wait
        await wait.value
    }

    private func connectOrLaunch() async throws -> (DaemonConnection, Hello) {
        do {
            let (running, hello) = try await openConnection()
            guard try await isOutdated(running, hello) else {
                return (running, hello)
            }

            _ = try? await running.call(Methods.daemonShutdown, ShutdownParams(force: false))
            await running.close()
            await waitUntilGone()
        } catch DaemonConnection.ConnectionError.notListening {
            // Nobody listens: start a daemon.
        } catch EngineError.notConnected {
            // It was exiting just as the app connected.
            await waitUntilGone()
        }

        guard let executable = launcher.executable else {
            throw LaunchError.notInstalled
        }

        try launcher.launch(executable, dataDirectory: dataDirectory)
        return try await waitForDaemon()
    }

    /// True for an idle daemon that's older than the one inside the app, such as after an update.
    private func isOutdated(_ connection: DaemonConnection, _ hello: Hello) async throws -> Bool {
        guard
            let bundledVersion,
            hello.daemonVersion.allSatisfy({ $0.isNumber || $0 == "." }),
            hello.daemonVersion.compare(bundledVersion, options: .numeric) == .orderedAscending
        else {
            return false
        }

        let status = try await connection.call(Methods.daemonStatus, Empty())
        return status.activeJobs.isEmpty && status.activeVerifyTasks.isEmpty
    }

    private func waitForDaemon() async throws -> (DaemonConnection, Hello) {
        let deadline = ContinuousClock.now + .seconds(10)
        while true {
            do {
                return try await openConnection()
            } catch DaemonConnection.ConnectionError.notListening {
                guard ContinuousClock.now < deadline else {
                    throw LaunchError.noAnswer(logPath: logPath)
                }

                try await Task.sleep(for: .milliseconds(50))
            }
        }
    }

    private func waitUntilGone() async {
        let deadline = ContinuousClock.now + .seconds(10)
        while ContinuousClock.now < deadline, let (connection, _) = try? await openConnection() {
            await connection.close()
            try? await Task.sleep(for: .milliseconds(50))
        }
    }

    private var logPath: String {
        dataDirectory.appending(path: "wrangled.log").path(percentEncoded: false)
    }

    // MARK: - State

    private func loadEverything(missedEvents: Bool) async throws {
        try await reloadJobs()
        try await reloadDrives()
        try await reloadPresets()

        // The details of a job that ran while the app wasn't looking are only in its report.
        if missedEvents {
            for job in jobList.value where job.report != nil {
                try? await loadReport(id: job.id)
            }
        }
        await refreshChecks()
    }

    /// The job list doesn't have the names that cards were given, so recent jobs would all be called "Untitled".
    private func loadRecentReports() async {
        for job in jobList.value.prefix(20) where !job.isActive && job.report == nil {
            guard !Task.isCancelled else {
                return
            }

            try? await loadReport(id: job.id)
        }
    }

    private func handle(_ envelope: EventEnvelope) async {
        lastSequence = envelope.seq

        switch envelope.event {
        case .volumeMounted, .volumeUnmounted:
            try? await reloadDrives()

        case let .verifyProgress(progress):
            await updateCheck(id: progress.taskId, filesDone: progress.filesDone)

        case let .verifyDone(done):
            await refreshCheck(id: done.taskId)

        case .unrecognized:
            break

        default:
            await handleJobEvent(envelope.event)
        }
    }

    // MARK: - Failures

    enum LaunchError: Error {
        case notInstalled
        case noAnswer(logPath: String)
    }
}

private extension EngineFailure {
    init(_ error: Error) {
        self = switch error {
        case Engine.LaunchError.notInstalled:
            .notInstalled

        case let Engine.LaunchError.noAnswer(logPath):
            .notResponding(message: "It started, but didn’t answer. See \(logPath).")

        case let EngineError.refused(code, message) where code == -32_003:
            .incompatible(message: message.capitalizedSentence)

        case let DaemonConnection.ConnectionError.pathTooLong(path):
            .notResponding(message: "The path of its socket is too long for macOS: \(path)")

        default:
            .notResponding(message: error.localizedDescription)
        }
    }
}
