#if DEBUG
import Core
import Fixtures
import SwiftUI

public extension MenuBarFeature.Factory {
    static func preview(
        jobStore: JobStore = MockJobStore(jobs: []),
        driveStore: DriveStore = MockDriveStore(),
        volumeAccess: VolumeAccess = MockVolumeAccess(),
        fileViewer: FileViewer = MockFileViewer(),
        settings: DriveSettings = MockDriveSettings()
    ) -> Self {
        Self(
            jobStore: jobStore,
            driveStore: driveStore,
            volumeAccess: volumeAccess,
            fileViewer: fileViewer,
            settings: settings
        )
    }
}

#Preview("New card") {
    @Previewable @State var menuBar = MenuBarFeature.Factory.preview().make(onOpenJob: { _ in })

    menuBar.previewPanel()
}

#Preview("Copying") {
    @Previewable @State var menuBar = MenuBarFeature.Factory
        .preview(jobStore: MockJobStore(jobs: [.running]))
        .make(onOpenJob: { _ in })

    menuBar.previewPanel()
}

private extension MenuBarFeature {
    @MainActor
    func previewPanel() -> some View {
        MenuBarPanel(
            model: model,
            onOpenApp: { _ in },
            onClose: {}
        )
        .onAppear(perform: model.start)
    }
}
#endif
