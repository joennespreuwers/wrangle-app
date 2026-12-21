/// Why there's no connection with the daemon.
public enum EngineFailure: Equatable, Sendable {
    /// No daemon is running, and the app has none to start.
    case notInstalled
    /// The daemon speaks another major version of the API.
    case incompatible(message: String)
    case notResponding(message: String)
}
