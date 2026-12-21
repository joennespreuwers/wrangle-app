import Core

public extension JobDetailFeature {
    struct Factory: Sendable {
        private let jobStore: JobStore
        private let fileViewer: FileViewer

        public init(jobStore: JobStore, fileViewer: FileViewer) {
            self.jobStore = jobStore
            self.fileViewer = fileViewer
        }

        public func make(jobID: Job.ID) -> JobDetailFeature {
            JobDetailFeature(model: JobDetailModel(
                jobID: jobID,
                jobStore: jobStore,
                fileViewer: fileViewer
            ))
        }
    }
}
