/// Whether the app can talk to `wrangled`, the daemon that does all the copying.
public enum EngineState: Equatable, Sendable {
    case connecting
    case connected(EngineInfo)
    case unavailable(EngineFailure)

    public var isConnected: Bool {
        if case .connected = self {
            true
        } else {
            false
        }
    }
}
