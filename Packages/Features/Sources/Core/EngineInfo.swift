/// The daemon the app is connected to.
public struct EngineInfo: Equatable, Sendable {
    public let version: String
    public let apiVersion: String
    public let dataDirectory: String

    /// A mock or a replayed recording. Nothing it says about files is true, so the app has to show that.
    public var isSimulated: Bool {
        version.contains("mock") || version.contains("replay")
    }

    public init(
        version: String,
        apiVersion: String,
        dataDirectory: String
    ) {
        self.version = version
        self.apiVersion = apiVersion
        self.dataDirectory = dataDirectory
    }
}
