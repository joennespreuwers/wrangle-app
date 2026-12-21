public protocol EngineMonitor: Sendable {
    /// Starts with the current state, and continues with every change.
    func engineStates() async -> AsyncStream<EngineState>
    /// Tries to connect now, instead of at the next automatic attempt.
    func reconnect() async
}
