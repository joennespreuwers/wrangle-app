import Core
import Foundation
import Network
import Synchronization
import WrangleAPI

/// One connection to the daemon, after the handshake.
///
/// The daemon handles the calls of one connection in order, so a slow call delays the ones after it. That's why
/// ``Engine`` uses a separate connection for each slow call.
actor DaemonConnection {
    /// Every event since the subscription. Ends when the connection does.
    nonisolated let events: AsyncStream<EventEnvelope>

    private let connection: NWConnection
    private let eventContinuation: AsyncStream<EventEnvelope>.Continuation
    private var buffer = LineBuffer()
    private var pendingCalls = [UInt64: CheckedContinuation<Data, Error>]()
    private var lastID: UInt64 = 0
    private var isClosed = false

    private init(connection: NWConnection) {
        self.connection = connection
        (self.events, self.eventContinuation) = AsyncStream.makeStream()
    }

    /// Connects and does the handshake.
    static func open(socketPath: String, client: String) async throws -> (DaemonConnection, Hello) {
        // `sockaddr_un` has room for 104 bytes, including the terminating zero.
        guard socketPath.utf8.count < 104 else {
            throw ConnectionError.pathTooLong(socketPath)
        }

        let socket = NWConnection(to: .unix(path: socketPath), using: .tcp)
        try await start(socket)

        let daemon = DaemonConnection(connection: socket)
        Task {
            await daemon.receive()
        }

        // A daemon that accepts the connection but never answers would otherwise block the app forever.
        let timeout = Task {
            try await Task.sleep(for: .seconds(10))
            await daemon.close()
        }
        defer {
            timeout.cancel()
        }

        do {
            let hello = try await daemon.call(
                Methods.apiHello,
                HelloParams(client: client, apiVersion: WrangleAPI.version)
            )
            return (daemon, hello)
        } catch {
            await daemon.close()
            throw error
        }
    }

    func call<Params, Result>(_ method: APIMethod<Params, Result>, _ params: Params) async throws -> Result {
        guard !isClosed else {
            throw EngineError.notConnected
        }

        lastID += 1
        let id = lastID
        var line = try JSONEncoder().encode(RPCRequest(
            id: id,
            method: method,
            params: params
        ))
        line.append(UInt8(ascii: "\n"))

        let reply = try await reply(to: line, id: id)
        do {
            return try JSONDecoder().decode(DaemonReply<Result>.self, from: reply).result
        } catch {
            throw EngineError.invalidReply(message: "\(method.name): \(error)")
        }
    }

    func close() {
        guard !isClosed else {
            return
        }

        isClosed = true
        connection.cancel()
        eventContinuation.finish()
        for call in pendingCalls.values {
            call.resume(throwing: EngineError.notConnected)
        }
        pendingCalls = [:]
    }

    private func reply(to line: Data, id: UInt64) async throws -> Data {
        try await withTaskCancellationHandler(
            operation: {
                try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Data, Error>) in
                    send(
                        line,
                        id: id,
                        continuation: continuation
                    )
                }
            },
            onCancel: {
                Task {
                    await cancelCall(id: id)
                }
            }
        )
    }

    private func send(
        _ line: Data,
        id: UInt64,
        continuation: CheckedContinuation<Data, Error>
    ) {
        guard !Task.isCancelled else {
            continuation.resume(throwing: CancellationError())
            return
        }

        pendingCalls[id] = continuation
        let completion = NWConnection.SendCompletion.contentProcessed { [weak self] error in
            guard error != nil else {
                return
            }

            Task { [weak self] in
                await self?.close()
            }
        }
        connection.send(content: line, completion: completion)
    }

    private func cancelCall(id: UInt64) {
        pendingCalls.removeValue(forKey: id)?.resume(throwing: CancellationError())
    }

    // MARK: - Receiving

    private func receive() async {
        while !isClosed {
            do {
                let data = try await nextChunk()
                for line in buffer.append(data) {
                    handle(line)
                }
            } catch {
                close()
            }
        }
    }

    private func nextChunk() async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            connection.receive(minimumIncompleteLength: 1, maximumLength: 1 << 18) { data, _, _, error in
                if let data, !data.isEmpty {
                    continuation.resume(returning: data)
                } else {
                    continuation.resume(throwing: error ?? ConnectionError.ended)
                }
            }
        }
    }

    private func handle(_ line: Data) {
        let decoder = JSONDecoder()
        guard let message = try? decoder.decode(DaemonMessage.self, from: line) else {
            return
        }

        if message.method == "event" {
            // An event that a newer daemon sends and this version can't read is skipped, as the API asks.
            if let notification = try? decoder.decode(DaemonNotification.self, from: line) {
                eventContinuation.yield(notification.params)
            }
            return
        }

        guard let id = message.id, let call = pendingCalls.removeValue(forKey: id) else {
            return
        }

        if let error = message.error {
            call.resume(throwing: EngineError.refused(code: error.code, message: error.message))
        } else {
            call.resume(returning: line)
        }
    }

    // MARK: - Connecting

    enum ConnectionError: Error {
        case notListening
        case pathTooLong(String)
        case ended
    }

    private static func start(_ connection: NWConnection) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let pending = Mutex<CheckedContinuation<Void, Error>?>(continuation)
            let finish = { @Sendable (result: Result<Void, Error>) in
                pending.withLock({ $0.take() })?.resume(with: result)
            }

            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    finish(.success(()))

                // There's no point in waiting for a local socket: either someone listens or nobody does.
                case .waiting, .failed:
                    connection.cancel()
                    finish(.failure(ConnectionError.notListening))

                case .cancelled:
                    finish(.failure(ConnectionError.notListening))

                case .setup, .preparing:
                    break

                @unknown default:
                    break
                }
            }
            connection.start(queue: DispatchQueue(label: "org.wrangle.app.connection"))
        }
    }
}
