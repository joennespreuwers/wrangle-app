import Core

public extension ClipSearchFeature {
    struct Factory: Sendable {
        private let clipCatalog: ClipCatalog
        private let fileViewer: FileViewer

        public init(clipCatalog: ClipCatalog, fileViewer: FileViewer) {
            self.clipCatalog = clipCatalog
            self.fileViewer = fileViewer
        }

        @MainActor
        public func make(onOpenJob: @escaping (Job.ID) -> Void) -> ClipSearchFeature {
            ClipSearchFeature(
                model: ClipSearchModel(
                    clipCatalog: clipCatalog,
                    fileViewer: fileViewer,
                    onOpenJob: onOpenJob
                )
            )
        }
    }
}
