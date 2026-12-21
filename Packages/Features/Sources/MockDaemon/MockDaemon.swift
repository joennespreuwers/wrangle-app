import Foundation
import Synchronization
import WrangleAPI

/// Speaks the daemon's API over a real socket, but copies nothing: its cards, drives and verdicts are made up.
///
/// For development and tests only. Its version contains "mock", which makes the app show that nothing is real.
public final class MockDaemon: Sendable {
    public static let version = "0.3.3-mock"

    let world: Mutex<MockWorld>
    let pace: MockPace

    private let dataDirectory: URL
    private let server: MockServer

    public init(
        dataDirectory: URL,
        pace: MockPace = .demo,
        world: MockWorld = .demo
    ) throws {
        self.dataDirectory = dataDirectory
        self.pace = pace
        self.world = Mutex(world)
        self.server = try MockServer(socketPath: DaemonEndpoint.socketPath(dataDirectory: dataDirectory))
    }

    public func start() {
        server.start { [weak self] line, client in
            self?.reply(to: line, from: client)
        }
    }

    /// Stops listening and closes every connection, like a daemon that crashed.
    public func stop() {
        server.stop()
    }

    // MARK: - Events

    func emit(_ event: Event) {
        // One lock for numbering and sending, so clients get the events in order.
        world.withLock { world in
            let envelope = world.record(event)
            guard let line = try? JSONEncoder().encode(Notification(params: envelope)) else {
                return
            }

            for client in world.subscribers {
                server.send(line, to: client)
            }
        }
    }

    private struct Notification: Encodable {
        let jsonrpc = "2.0"
        let method = "event"
        let params: EventEnvelope
    }

    // MARK: - Replies

    private func reply(to line: Data, from client: Int32) -> Data? {
        guard let request = try? JSONDecoder().decode(MockRequest.self, from: line) else {
            return nil
        }

        do {
            return try result(
                of: request,
                line: line,
                client: client
            )
        } catch let error as RpcError {
            return try? JSONEncoder().encode(MockErrorReply(id: request.id, error: error))
        } catch {
            let internalError = RpcError(code: -32_603, message: String(describing: error))
            return try? JSONEncoder().encode(MockErrorReply(id: request.id, error: internalError))
        }
    }

    // One case per method.
    // swiftlint:disable:next cyclomatic_complexity function_body_length
    private func result(
        of request: MockRequest,
        line: Data,
        client: Int32
    ) throws -> Data {
        func answer<Params: Decodable, Result: Encodable>(
            _: APIMethod<Params, Result>,
            _ body: (Params) throws -> Result
        ) throws -> Data {
            let params = try JSONDecoder().decode(MockParams<Params>.self, from: line).params
            return try JSONEncoder().encode(MockReply(id: request.id, result: body(params)))
        }

        switch request.method {
        case Methods.apiHello.name:
            return try answer(Methods.apiHello, hello)

        case Methods.daemonStatus.name:
            return try answer(Methods.daemonStatus, { _ in status() })

        case Methods.subscribe.name:
            return try answer(Methods.subscribe, { subscribe(client, since: $0.sinceSeq) })

        case Methods.jobPlan.name:
            return try answer(Methods.jobPlan, plan)

        case Methods.jobStart.name:
            return try answer(Methods.jobStart, start)

        case Methods.jobPause.name:
            return try answer(Methods.jobPause, { try pause($0.jobId) })

        case Methods.jobResume.name:
            return try answer(Methods.jobResume, resume)

        case Methods.jobCancel.name:
            return try answer(Methods.jobCancel, { try cancel($0.jobId) })

        case Methods.jobList.name:
            return try answer(Methods.jobList, { list in
                world.withLock({ $0.jobs.prefix(Int(list.limit ?? 20)).map(\.info) })
            })

        case Methods.jobGet.name:
            return try answer(Methods.jobGet, { try job($0.jobId).detail })

        case Methods.cardList.name:
            return try answer(Methods.cardList, { _ in world.withLock({ $0.jobs.compactMap(\.card) }) })

        case Methods.volumeList.name:
            return try answer(Methods.volumeList, { _ in world.withLock(\.volumes) })

        case Methods.presetList.name:
            return try answer(Methods.presetList, { _ in presetList() })

        case Methods.presetGet.name:
            return try answer(Methods.presetGet, { try preset(named: $0.name) })

        case Methods.presetSave.name:
            return try answer(Methods.presetSave, { save in
                world.withLock({ $0.presets[save.name] = save.preset })
                return Empty()
            })

        case Methods.presetDelete.name:
            return try answer(Methods.presetDelete, { deleted in
                world.withLock({ $0.presets[deleted.name] = nil })
                return Empty()
            })

        case Methods.verifyStart.name:
            return try answer(Methods.verifyStart, { startCheck(path: $0.path) })

        case Methods.verifyGet.name:
            return try answer(Methods.verifyGet, { try check($0.taskId) })

        case Methods.verifyCancel.name:
            return try answer(Methods.verifyCancel, { try cancelCheck($0.taskId) })

        case Methods.catalogSearch.name:
            return try answer(Methods.catalogSearch, search)

        default:
            throw RpcError(code: -32_601, message: "unknown method \(request.method)")
        }
    }

    private func hello(_ params: HelloParams) throws -> Hello {
        guard params.apiVersion.split(separator: ".").first == WrangleAPI.version.split(separator: ".").first else {
            throw RpcError(code: -32_003, message: "\(params.client) speaks another API version")
        }

        return Hello(
            apiVersion: WrangleAPI.version,
            daemonVersion: Self.version,
            pid: UInt32(ProcessInfo.processInfo.processIdentifier),
            dataDir: dataDirectory.path(percentEncoded: false)
        )
    }

    private func status() -> DaemonStatus {
        world.withLock { world in
            DaemonStatus(
                apiVersion: WrangleAPI.version,
                daemonVersion: Self.version,
                pid: UInt32(ProcessInfo.processInfo.processIdentifier),
                dataDir: dataDirectory.path(percentEncoded: false),
                startedUnix: 0,
                activeJobs: world.jobs.filter({ $0.detail.state == .running }).map(\.detail.jobId),
                activeVerifyTasks: [],
                clients: 1,
                lastSeq: world.lastSequence
            )
        }
    }

    private func subscribe(_ client: Int32, since: UInt64?) -> Subscribed {
        world.withLock { world in
            world.subscribers.insert(client)
            return Subscribed(seq: world.lastSequence, missed: since.map({ $0 < world.lastSequence }) ?? false)
        }
    }

    private func presetList() -> [PresetInfo] {
        world.withLock { world in
            world.presets.sorted(by: { $0.key < $1.key }).map { name, preset in
                PresetInfo(
                    name: name,
                    displayName: preset.name,
                    color: preset.color,
                    error: nil
                )
            }
        }
    }

    private func search(_ params: SearchParams) -> [CatalogueHit] {
        world.withLock { world in
            world.jobs.flatMap(\.hits).filter({ $0.path.localizedCaseInsensitiveContains(params.query) })
        }
    }

    func preset(named name: String) throws -> Preset {
        guard let preset = world.withLock({ $0.presets[name] }) else {
            throw RpcError(code: -32_001, message: "no preset named \(name)")
        }

        return preset
    }

    func job(_ id: String) throws -> MockJob {
        guard let job = world.withLock({ $0.jobs.first(where: { $0.detail.jobId == id }) }) else {
            throw RpcError(code: -32_001, message: "no job \(id)")
        }

        return job
    }
}

extension RpcError: @retroactive Error {}
