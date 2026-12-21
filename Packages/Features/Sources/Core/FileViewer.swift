/// Shows files outside the app.
public protocol FileViewer: Sendable {
    func reveal(_ paths: [String])
    func open(_ path: String)
}
