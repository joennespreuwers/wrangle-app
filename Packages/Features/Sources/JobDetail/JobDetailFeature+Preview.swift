#if DEBUG
import Core
import Fixtures
import SwiftUI

public extension JobDetailFeature.Factory {
    static func preview(
        jobStore: JobStore = MockJobStore(),
        fileViewer: FileViewer = MockFileViewer()
    ) -> Self {
        Self(jobStore: jobStore, fileViewer: fileViewer)
    }
}

#Preview("Safe") {
    @Previewable @State var detail = JobDetailFeature.Factory
        .preview(jobStore: MockJobStore(jobs: [.safe]))
        .make(jobID: Job.safe.id)

    detail.makeView()
}

#Preview("Not safe") {
    @Previewable @State var detail = JobDetailFeature.Factory
        .preview(jobStore: MockJobStore(jobs: [.partial]))
        .make(jobID: Job.partial.id)

    detail.makeView()
}

#Preview("Running") {
    @Previewable @State var detail = JobDetailFeature.Factory
        .preview(jobStore: MockJobStore(jobs: [.running]))
        .make(jobID: Job.running.id)

    detail.makeView()
}

#Preview("Paused") {
    @Previewable @State var detail = JobDetailFeature.Factory
        .preview(jobStore: MockJobStore(jobs: [.paused]))
        .make(jobID: Job.paused.id)

    detail.makeView()
}

#Preview("Unknown job") {
    @Previewable @State var detail = JobDetailFeature.Factory
        .preview(jobStore: MockJobStore(jobs: []))
        .make(jobID: "gone")

    detail.makeView()
}
#endif
