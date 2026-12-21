import AppKit
import Core

struct WorkspaceFileViewer: FileViewer {
    func reveal(_ paths: [String]) {
        NSWorkspace.shared.activateFileViewerSelecting(paths.map({ URL(filePath: $0) }))
    }

    func open(_ path: String) {
        NSWorkspace.shared.open(URL(filePath: path))
    }
}
