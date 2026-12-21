import Darwin
import Foundation
import Synchronization

/// A Unix socket that exchanges lines of JSON. A thread per connection is enough for a mock.
final class MockServer: Sendable {
    typealias Handler = @Sendable (_ line: Data, _ client: Int32) -> Data?

    private let listener: Int32
    private let clients = Mutex<Set<Int32>>([])

    init(socketPath: String) throws {
        try FileManager.default.createDirectory(
            at: URL(filePath: socketPath).deletingLastPathComponent(),
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        unlink(socketPath)

        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let capacity = MemoryLayout.size(ofValue: address.sun_path)
        guard socketPath.utf8.count < capacity else {
            throw POSIXError(.ENAMETOOLONG)
        }

        withUnsafeMutableBytes(of: &address.sun_path, { $0.copyBytes(from: socketPath.utf8) })

        let descriptor = socket(
            AF_UNIX,
            SOCK_STREAM,
            0
        )
        let isBound = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { pointer in
                bind(
                    descriptor,
                    pointer,
                    socklen_t(MemoryLayout<sockaddr_un>.size)
                ) == 0
            }
        }
        guard isBound, listen(descriptor, 16) == 0 else {
            let error = POSIXErrorCode(rawValue: errno) ?? .EIO
            close(descriptor)
            throw POSIXError(error)
        }

        self.listener = descriptor
    }

    func start(handler: @escaping Handler) {
        Thread.detachNewThread { [listener, weak self] in
            while true {
                let client = accept(
                    listener,
                    nil,
                    nil
                )
                guard client >= 0, let self else {
                    return
                }

                var isOn: Int32 = 1
                setsockopt(
                    client,
                    SOL_SOCKET,
                    SO_NOSIGPIPE,
                    &isOn,
                    socklen_t(MemoryLayout<Int32>.size)
                )
                clients.withLock({ _ = $0.insert(client) })
                Thread.detachNewThread { [weak self] in
                    self?.serve(client, handler: handler)
                }
            }
        }
    }

    func send(_ line: Data, to client: Int32) {
        clients.withLock { clients in
            guard clients.contains(client) else {
                return
            }

            let bytes = [UInt8](line) + [UInt8(ascii: "\n")]
            var sent = 0
            while sent < bytes.count {
                let count = bytes[sent...].withUnsafeBytes { rest in
                    write(
                        client,
                        rest.baseAddress,
                        rest.count
                    )
                }
                guard count > 0 else {
                    return
                }

                sent += count
            }
        }
    }

    func stop() {
        shutdown(listener, SHUT_RDWR)
        close(listener)
        clients.withLock { clients in
            for client in clients {
                shutdown(client, SHUT_RDWR)
            }
        }
    }

    private func serve(_ client: Int32, handler: Handler) {
        var buffer = Data()
        var chunk = [UInt8](repeating: 0, count: 1 << 16)
        while true {
            let count = read(
                client,
                &chunk,
                chunk.count
            )
            guard count > 0 else {
                break
            }

            buffer.append(contentsOf: chunk[..<count])
            while let end = buffer.firstIndex(of: UInt8(ascii: "\n")) {
                let line = Data(buffer[..<end])
                buffer = Data(buffer[buffer.index(after: end)...])
                if let reply = handler(line, client) {
                    send(reply, to: client)
                }
            }
        }

        clients.withLock { clients in
            clients.remove(client)
            _ = close(client)
        }
    }
}
