#if DEBUG
import Core

public struct MockFileViewer: FileViewer {
    public init() {}

    public func reveal(_: [String]) {}

    public func open(_: String) {}
}
#endif
