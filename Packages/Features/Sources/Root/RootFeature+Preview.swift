#if DEBUG
import ClipSearch
import Core
import Fixtures
import FolderCheck
import JobDetail
import MenuBar
import Offload
import PresetList
import SwiftUI

extension RootFeature.Factory {
    static func preview(
        engineMonitor: EngineMonitor = MockEngineMonitor(),
        jobStore: JobStore = MockJobStore(),
        announce: @escaping @Sendable (JobAnnouncement) async -> Void = { _ in }
    ) -> Self {
        Self(
            engineMonitor: engineMonitor,
            jobStore: jobStore,
            settings: MockDriveSettings(),
            offloadFactory: .preview(jobStore: jobStore),
            jobDetailFactory: .preview(jobStore: jobStore),
            folderCheckFactory: .preview(),
            clipSearchFactory: .preview(),
            presetListFactory: .preview(),
            menuBarFactory: .preview(jobStore: jobStore),
            announce: announce
        )
    }
}

#Preview("Connected") {
    @Previewable @State var root = RootFeature.Factory.preview().make()

    root.makeView()
}

#Preview("No engine") {
    @Previewable @State var root = RootFeature.Factory
        .preview(engineMonitor: MockEngineMonitor(state: .unavailable(.notInstalled)))
        .make()

    root.makeView()
}
#endif
