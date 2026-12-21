#if DEBUG
import Core

public struct MockEngineMonitor: EngineMonitor {
    private let state: EngineState

    public init(state: EngineState = .connected(.mock)) {
        self.state = state
    }

    public func engineStates() -> AsyncStream<EngineState> {
        AsyncStream { continuation in
            continuation.yield(state)
        }
    }

    public func reconnect() {}
}

public extension EngineInfo {
    static let mock = Self(
        version: "0.3.3",
        apiVersion: "1.2.0",
        dataDirectory: "/tmp/wrangle"
    )
}
#endif
