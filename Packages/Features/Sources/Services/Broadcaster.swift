import Foundation

/// A value that several streams follow. Each stream starts with the current value and only keeps the newest.
struct Broadcaster<Value: Equatable & Sendable> {
    private(set) var value: Value

    private var continuations = [UUID: AsyncStream<Value>.Continuation]()

    init(_ value: Value) {
        self.value = value
    }

    mutating func send(_ newValue: Value) {
        guard newValue != value else {
            return
        }

        value = newValue
        for continuation in continuations.values {
            continuation.yield(newValue)
        }
    }

    mutating func makeStream(onTermination: @escaping @Sendable (UUID) -> Void) -> AsyncStream<Value> {
        let id = UUID()
        let (stream, continuation) = AsyncStream.makeStream(of: Value.self, bufferingPolicy: .bufferingNewest(1))
        continuation.onTermination = { _ in
            onTermination(id)
        }
        continuation.yield(value)
        continuations[id] = continuation
        return stream
    }

    mutating func removeStream(id: UUID) {
        continuations[id] = nil
    }
}
